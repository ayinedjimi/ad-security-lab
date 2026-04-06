#Requires -RunAsAdministrator
# StarParrot Lab — Join Domain
# Joint cette machine au domaine corp.lab

$dcIP       = if ($env:DC_IP)       { $env:DC_IP }       else { "192.168.56.10" }
$domain     = if ($env:DOMAIN)      { $env:DOMAIN }      else { "corp.lab" }
$netbios    = if ($env:NETBIOS)     { $env:NETBIOS }     else { "CORP" }
$safePass   = if ($env:SAFE_PASSWORD) { $env:SAFE_PASSWORD } else { "P@ssw0rd!Lab2024" }

Write-Host "=== Jonction au domaine ===" -ForegroundColor Cyan
Write-Host "  DC: $dcIP | Domain: $domain"

# ── 1. Configurer DNS ────────────────────────────────────
Write-Host "[1/3] Configuration DNS → DC..." -ForegroundColor Yellow
$adapter = Get-NetAdapter | Where-Object {$_.Status -eq "Up"} | Select-Object -First 1
Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses $dcIP
Write-Host "  [+] DNS pointé vers $dcIP" -ForegroundColor Green

# ── 2. Attendre que le DC soit accessible ────────────────
Write-Host "[2/3] Attente du DC..." -ForegroundColor Yellow
$maxRetries = 30
for ($i = 0; $i -lt $maxRetries; $i++) {
    $result = Resolve-DnsName $domain -ErrorAction SilentlyContinue
    if ($result) {
        Write-Host "  [+] DC accessible via DNS" -ForegroundColor Green
        break
    }
    Write-Host "  [~] Tentative $($i+1)/$maxRetries..." -ForegroundColor Yellow
    Start-Sleep -Seconds 10
}

# ── 3. Joindre le domaine ────────────────────────────────
Write-Host "[3/3] Jonction au domaine $domain..." -ForegroundColor Yellow
$cred = New-Object PSCredential("$netbios\Administrator",
    (ConvertTo-SecureString $safePass -AsPlainText -Force))

try {
    Add-Computer -DomainName $domain -Credential $cred `
        -OUPath "OU=Workstations,OU=StarParrot-Lab,$(([ADSI]'LDAP://RootDSE').defaultNamingContext)" `
        -Force -ErrorAction Stop
    Write-Host "  [+] Jonction réussie !" -ForegroundColor Green
    Write-Host "  [+] Redémarrage dans 10s..." -ForegroundColor Yellow
    Start-Sleep 10
    Restart-Computer -Force
} catch {
    Write-Host "  [-] Échec : $_" -ForegroundColor Red
    Write-Host "  [-] Vérifiez la connectivité DNS vers $dcIP" -ForegroundColor Red
}
