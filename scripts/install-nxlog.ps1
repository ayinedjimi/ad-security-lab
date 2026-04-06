#Requires -RunAsAdministrator
# StarParrot Lab — Install NXLog CE pour forwarding temps réel
# Envoie les logs Security/PS/Sysmon vers un collecteur syslog

param(
    [string]$SyslogHost = "192.168.56.1",  # L'hôte Hyper-V par défaut
    [int]$SyslogPort = 1514
)

Write-Host "=== Installation NXLog CE ===" -ForegroundColor Cyan

# ── 1. Télécharger NXLog CE ──────────────────────────────
$nxlogUrl = "https://nxlog.co/system/files/products/files/348/nxlog-ce-3.2.2329.msi"
$nxlogMsi = "$env:TEMP\nxlog-ce.msi"
$nxlogDir = "C:\Program Files\nxlog"

if (!(Test-Path "$nxlogDir\nxlog.exe")) {
    Write-Host "[1/3] Téléchargement NXLog CE..." -ForegroundColor Yellow
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $nxlogUrl -OutFile $nxlogMsi -UseBasicParsing -ErrorAction Stop
        Write-Host "  [+] Téléchargé" -ForegroundColor Green

        Write-Host "[2/3] Installation..." -ForegroundColor Yellow
        Start-Process msiexec.exe -ArgumentList "/i `"$nxlogMsi`" /quiet /norestart" -Wait
        Write-Host "  [+] NXLog installé" -ForegroundColor Green
    } catch {
        Write-Host "  [-] Échec téléchargement NXLog — configuration manuelle nécessaire" -ForegroundColor Red
        Write-Host "  [-] Téléchargez depuis https://nxlog.co/downloads/nxlog-ce" -ForegroundColor Yellow
    }
} else {
    Write-Host "[1/3] NXLog déjà installé" -ForegroundColor Green
}

# ── 2. Configuration NXLog ───────────────────────────────
Write-Host "[3/3] Configuration NXLog..." -ForegroundColor Yellow
$nxlogConf = @"
## StarParrot Lab — NXLog Configuration
## Forward Security + PowerShell + Sysmon logs via TCP/Syslog

define ROOT C:\Program Files\nxlog
define CERTDIR %ROOT%\cert
define CONFDIR %ROOT%\conf
define LOGDIR  %ROOT%\data
define LOGFILE %LOGDIR%\nxlog.log

Moduledir %ROOT%\modules
CacheDir  %ROOT%\data
Pidfile   %ROOT%\data\nxlog.pid
SpoolDir  %ROOT%\data

<Extension _syslog>
    Module  xm_syslog
</Extension>

<Extension _json>
    Module  xm_json
</Extension>

# ── Sources ──────────────────────────────────────────────

<Input security_log>
    Module  im_msvistalog
    Query   <QueryList>\
                <Query Id="0">\
                    <Select Path="Security">*</Select>\
                </Query>\
            </QueryList>
    Exec    `$Message = to_json();
</Input>

<Input powershell_log>
    Module  im_msvistalog
    Query   <QueryList>\
                <Query Id="0">\
                    <Select Path="Microsoft-Windows-PowerShell/Operational">*</Select>\
                    <Select Path="Windows PowerShell">*</Select>\
                </Query>\
            </QueryList>
    Exec    `$Message = to_json();
</Input>

<Input sysmon_log>
    Module  im_msvistalog
    Query   <QueryList>\
                <Query Id="0">\
                    <Select Path="Microsoft-Windows-Sysmon/Operational">*</Select>\
                </Query>\
            </QueryList>
    Exec    `$Message = to_json();
</Input>

<Input directory_service>
    Module  im_msvistalog
    Query   <QueryList>\
                <Query Id="0">\
                    <Select Path="Directory Service">*</Select>\
                </Query>\
            </QueryList>
    Exec    `$Message = to_json();
</Input>

# ── Destination ──────────────────────────────────────────

<Output syslog_out>
    Module  om_tcp
    Host    $SyslogHost
    Port    $SyslogPort
    Exec    to_syslog_bsd();
</Output>

# ── Routes ───────────────────────────────────────────────

<Route security_route>
    Path    security_log => syslog_out
</Route>

<Route powershell_route>
    Path    powershell_log => syslog_out
</Route>

<Route sysmon_route>
    Path    sysmon_log => syslog_out
</Route>

<Route ds_route>
    Path    directory_service => syslog_out
</Route>
"@

$confPath = "$nxlogDir\conf\nxlog.conf"
if (Test-Path (Split-Path $confPath)) {
    $nxlogConf | Out-File $confPath -Encoding UTF8 -Force
    Write-Host "  [+] Config écrite: $confPath" -ForegroundColor Green
    Write-Host "  [+] Destination: ${SyslogHost}:${SyslogPort} (TCP)" -ForegroundColor Green
} else {
    Write-Host "  [-] Répertoire NXLog non trouvé — config sauvée dans C:\nxlog.conf" -ForegroundColor Yellow
    $nxlogConf | Out-File "C:\nxlog.conf" -Encoding UTF8 -Force
}

# ── 3. Démarrer le service ───────────────────────────────
try {
    Restart-Service nxlog -ErrorAction Stop
    Set-Service nxlog -StartupType Automatic
    Write-Host "  [+] Service NXLog démarré" -ForegroundColor Green
} catch {
    Write-Host "  [-] Service NXLog non démarré (sera actif après install manuelle)" -ForegroundColor Yellow
}

# ── Firewall ─────────────────────────────────────────────
New-NetFirewallRule -DisplayName "NXLog-Syslog-Out" -Direction Outbound -Protocol TCP `
    -RemotePort $SyslogPort -Action Allow -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "=== NXLog Configuré ===" -ForegroundColor Cyan
Write-Host "  Logs forwardés : Security, PowerShell, Sysmon, Directory Service"
Write-Host "  Destination     : ${SyslogHost}:${SyslogPort} (TCP/JSON)"
Write-Host "  Format          : BSD Syslog avec payload JSON"
Write-Host ""
Write-Host "  Pour recevoir côté StarParrot :" -ForegroundColor Yellow
Write-Host "    nc -l -p $SyslogPort     # test rapide"
Write-Host "    starparrot collect --syslog-port=$SyslogPort  # production"
