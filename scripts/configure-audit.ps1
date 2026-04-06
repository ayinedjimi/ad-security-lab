#Requires -RunAsAdministrator
# StarParrot Lab — Configuration Audit Avancé + WinRM
# Active TOUS les Event IDs nécessaires pour le monitoring temps réel

Import-Module ActiveDirectory

Write-Host "=== Configuration Audit Avancé ===" -ForegroundColor Cyan

# ── 1. Activer WinRM ──────────────────────────────────────
Write-Host "[1/6] Activation WinRM..." -ForegroundColor Yellow
Enable-PSRemoting -Force -SkipNetworkProfileCheck
Set-Item WSMan:\localhost\Client\TrustedHosts -Value "*" -Force
Set-Item WSMan:\localhost\Service\AllowUnencrypted -Value $true -Force
Set-Item WSMan:\localhost\Service\Auth\Basic -Value $true -Force

# Augmenter les limites WinRM
Set-Item WSMan:\localhost\Shell\MaxMemoryPerShellMB -Value 1024
Set-Item WSMan:\localhost\MaxTimeoutms -Value 1800000

# Firewall
New-NetFirewallRule -DisplayName "WinRM-HTTP" -Direction Inbound -Protocol TCP `
    -LocalPort 5985 -Action Allow -ErrorAction SilentlyContinue

Write-Host "  [+] WinRM activé et configuré" -ForegroundColor Green

# ── 2. Compte de service StarParrot ───────────────────────
Write-Host "[2/6] Création compte svc-starparrot..." -ForegroundColor Yellow
$svcPwd = ConvertTo-SecureString "St@rP@rr0t!2024" -AsPlainText -Force
try {
    New-ADUser -Name "svc-starparrot" -SamAccountName "svc-starparrot" `
        -UserPrincipalName "svc-starparrot@$((Get-ADDomain).DNSRoot)" `
        -AccountPassword $svcPwd -Enabled $true -PasswordNeverExpires $true `
        -Description "StarParrot audit service account" -ErrorAction Stop
    Write-Host "  [+] Compte créé" -ForegroundColor Green
} catch {
    Write-Host "  [=] Compte existe déjà" -ForegroundColor Yellow
}

# Droits de lecture
@("Event Log Readers", "Remote Management Users") | ForEach-Object {
    Add-ADGroupMember -Identity $_ -Members "svc-starparrot" -ErrorAction SilentlyContinue
}

# Droits de lecture AD (pour LDAP queries)
$domainDN = (Get-ADDomain).DistinguishedName
$acl = Get-Acl "AD:\$domainDN"
$svcSID = (Get-ADUser "svc-starparrot").SID
$readRule = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
    $svcSID, "ReadProperty,GenericExecute", "Allow",
    [System.DirectoryServices.ActiveDirectorySecurityInheritance]::SelfAndChildren
)
$acl.AddAccessRule($readRule)
Set-Acl "AD:\$domainDN" $acl -ErrorAction SilentlyContinue
Write-Host "  [+] Droits LDAP accordés" -ForegroundColor Green

# ── 3. Audit Policy avancée ───────────────────────────────
Write-Host "[3/6] Configuration Audit Policy avancée..." -ForegroundColor Yellow

$auditCategories = @(
    "Logon",
    "Logoff",
    "Account Lockout",
    "Special Logon",
    "Kerberos Authentication Service",
    "Kerberos Service Ticket Operations",
    "Credential Validation",
    "Directory Service Access",
    "Directory Service Changes",
    "Security Group Management",
    "User Account Management",
    "Computer Account Management",
    "Distribution Group Management",
    "Security State Change",
    "Process Creation",
    "Process Termination",
    "Audit Policy Change",
    "Authentication Policy Change",
    "MPSSVC Rule-Level Policy Change",
    "Sensitive Privilege Use",
    "File Share",
    "Detailed File Share",
    "SAM",
    "Certification Services",
    "Other Object Access Events"
)

foreach ($cat in $auditCategories) {
    auditpol /set /subcategory:"$cat" /success:enable /failure:enable 2>$null
}
Write-Host "  [+] $($auditCategories.Count) sous-catégories d'audit activées" -ForegroundColor Green

# ── 4. PowerShell Logging ─────────────────────────────────
Write-Host "[4/6] Activation PowerShell logging..." -ForegroundColor Yellow

# Script Block Logging
$regPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging"
New-Item -Path $regPath -Force | Out-Null
Set-ItemProperty -Path $regPath -Name "EnableScriptBlockLogging" -Value 1
Set-ItemProperty -Path $regPath -Name "EnableScriptBlockInvocationLogging" -Value 1

# Module Logging
$regPath2 = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging"
New-Item -Path $regPath2 -Force | Out-Null
Set-ItemProperty -Path $regPath2 -Name "EnableModuleLogging" -Value 1
New-Item -Path "$regPath2\ModuleNames" -Force | Out-Null
Set-ItemProperty -Path "$regPath2\ModuleNames" -Name "*" -Value "*"

# Transcription
$regPath3 = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\Transcription"
New-Item -Path $regPath3 -Force | Out-Null
Set-ItemProperty -Path $regPath3 -Name "EnableTranscripting" -Value 1
Set-ItemProperty -Path $regPath3 -Name "OutputDirectory" -Value "C:\PSTranscripts"
New-Item -Path "C:\PSTranscripts" -ItemType Directory -Force | Out-Null

Write-Host "  [+] PowerShell Script Block + Module + Transcription activés" -ForegroundColor Green

# ── 5. Process Command Line Logging ──────────────────────
Write-Host "[5/6] Activation Command Line logging..." -ForegroundColor Yellow
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit" `
    /v ProcessCreationIncludeCmdLine_Enabled /t REG_DWORD /d 1 /f | Out-Null
Write-Host "  [+] Command line dans les events 4688" -ForegroundColor Green

# ── 6. Agrandir les Event Logs ────────────────────────────
Write-Host "[6/6] Agrandissement des Event Logs..." -ForegroundColor Yellow

$logs = @{
    "Security" = 1073741824          # 1 GB
    "System" = 209715200              # 200 MB
    "Application" = 104857600         # 100 MB
    "Microsoft-Windows-PowerShell/Operational" = 209715200  # 200 MB
    "Microsoft-Windows-Sysmon/Operational" = 209715200      # 200 MB (si Sysmon installé)
}

foreach ($log in $logs.GetEnumerator()) {
    try {
        wevtutil sl $log.Key /ms:$($log.Value) 2>$null
        $sizeMB = [math]::Round($log.Value / 1MB)
        Write-Host "  [+] $($log.Key) → ${sizeMB} MB" -ForegroundColor Green
    } catch {
        Write-Host "  [-] $($log.Key) — skipped" -ForegroundColor Yellow
    }
}

# ── Résumé ────────────────────────────────────────────────
Write-Host ""
Write-Host "=== Configuration Audit Terminée ===" -ForegroundColor Cyan
Write-Host "  WinRM          : Activé (port 5985)"
Write-Host "  Compte service : svc-starparrot"
Write-Host "  Audit policy   : $($auditCategories.Count) catégories"
Write-Host "  PS Logging     : Script Block + Module + Transcription"
Write-Host "  Cmd Line       : Activé dans Event 4688"
Write-Host "  Log sizes      : Security=1GB, PS=200MB"
Write-Host ""
Write-Host "  Pour tester : winrm id -r:DC01 -u:svc-starparrot -p:St@rP@rr0t!2024" -ForegroundColor Yellow
