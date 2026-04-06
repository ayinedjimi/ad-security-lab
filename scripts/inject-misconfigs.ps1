#Requires -RunAsAdministrator
# StarParrot Lab — Injection de 28 Misconfigurations AD
# Crée des vulnérabilités détectables par StarParrot

Import-Module ActiveDirectory

$Domain = (Get-ADDomain).DistinguishedName
$DomainDNS = (Get-ADDomain).DNSRoot

Write-Host "=== Injection de Misconfigurations ===" -ForegroundColor Red

# ── 1. Mot de passe réversible ────────────────────────────
Write-Host "[1/28] Reversible encryption..." -ForegroundColor Yellow
Set-ADUser "vendor.acme" -AllowReversiblePasswordEncryption $true -ErrorAction SilentlyContinue
Write-Host "  [!] vendor.acme — reversible pwd enabled" -ForegroundColor Red

# ── 2. Password Never Expires ─────────────────────────────
Write-Host "[2/28] Password never expires..." -ForegroundColor Yellow
@("svc-backup","svc-sql","vendor.contoso","admin.it") | ForEach-Object {
    Set-ADUser $_ -PasswordNeverExpires $true -ErrorAction SilentlyContinue
}
Write-Host "  [!] 4 comptes — password never expires" -ForegroundColor Red

# ── 3. No Pre-Auth (AS-REP Roastable) ────────────────────
Write-Host "[3/28] AS-REP roastable..." -ForegroundColor Yellow
Set-ADAccountControl "vendor.fabrikam" -DoesNotRequirePreAuth $true -ErrorAction SilentlyContinue
Write-Host "  [!] vendor.fabrikam — no pre-auth" -ForegroundColor Red

# ── 4. Unconstrained Delegation ──────────────────────────
Write-Host "[4/28] Unconstrained delegation..." -ForegroundColor Yellow
Set-ADComputer "SQL01" -TrustedForDelegation $true -ErrorAction SilentlyContinue
Write-Host "  [!] SQL01 — unconstrained delegation" -ForegroundColor Red

# ── 5. SPN sur compte utilisateur (Kerberoastable) ───────
Write-Host "[5/28] Kerberoastable accounts..." -ForegroundColor Yellow
Set-ADUser "svc-sql" -ServicePrincipalNames @{Add="MSSQLSvc/SQL01.$DomainDNS`:1433"} -ErrorAction SilentlyContinue
Set-ADUser "svc-web" -ServicePrincipalNames @{Add="HTTP/WEB01.$DomainDNS"} -ErrorAction SilentlyContinue
Write-Host "  [!] 2 comptes avec SPN (kerberoastable)" -ForegroundColor Red

# ── 6. Admin dans Protected Users = NON ──────────────────
Write-Host "[6/28] Admins NOT in Protected Users..." -ForegroundColor Yellow
# On ajoute admin.it au Domain Admins mais PAS à Protected Users
Add-ADGroupMember "Domain Admins" -Members "admin.it" -ErrorAction SilentlyContinue
Write-Host "  [!] admin.it — Domain Admin sans Protected Users" -ForegroundColor Red

# ── 7. LAPS non déployé ──────────────────────────────────
Write-Host "[7/28] No LAPS..." -ForegroundColor Yellow
Write-Host "  [!] LAPS non installé (par défaut)" -ForegroundColor Red

# ── 8. Compte désactivé mais dans un groupe privilégié ───
Write-Host "[8/28] Disabled account in privileged group..." -ForegroundColor Yellow
try {
    New-ADUser -Name "old.admin" -SamAccountName "old.admin" `
        -AccountPassword (ConvertTo-SecureString "OldP@ss!123" -AsPlainText -Force) `
        -Enabled $false -Path "OU=Disabled,OU=StarParrot-Lab,$Domain" -ErrorAction Stop
} catch {}
Add-ADGroupMember "Domain Admins" -Members "old.admin" -ErrorAction SilentlyContinue
Write-Host "  [!] old.admin — disabled but Domain Admin" -ForegroundColor Red

# ── 9. Password vide autorisé ────────────────────────────
Write-Host "[9/28] PASSWD_NOTREQD..." -ForegroundColor Yellow
Set-ADAccountControl "vendor.external1" -PasswordNotRequired $true -ErrorAction SilentlyContinue
Write-Host "  [!] vendor.external1 — no password required" -ForegroundColor Red

# ── 10. AdminCount orphelin ──────────────────────────────
Write-Host "[10/28] Orphan AdminCount..." -ForegroundColor Yellow
Set-ADUser "jean.dupont" -Replace @{AdminCount=1} -ErrorAction SilentlyContinue
Write-Host "  [!] jean.dupont — AdminCount=1 orphelin" -ForegroundColor Red

# ── 11. GPP cpassword (simulé) ───────────────────────────
Write-Host "[11/28] GPP cpassword simulation..." -ForegroundColor Yellow
$gppPath = "\\$DomainDNS\SYSVOL\$DomainDNS\Policies"
$testGPO = Get-GPO -Name "SP-PasswordPolicy" -ErrorAction SilentlyContinue
if ($testGPO) {
    $gpoPath = "$gppPath\{$($testGPO.Id)}\Machine\Preferences\Groups"
    New-Item -Path $gpoPath -ItemType Directory -Force | Out-Null
    @"
<?xml version="1.0" encoding="utf-8"?>
<Groups clsid="{3125E937-EB16-4b4c-9934-544FC6D24D26}">
    <User clsid="{DF5F1855-51E5-4d24-8B1A-D9BDE98BA1D1}" name="LocalAdmin"
          newName="" cpassword="j1Uyj3Vx8TY9LtLZil2uAuZkFQA/4latT76ZwgdHdhw" />
</Groups>
"@ | Out-File "$gpoPath\Groups.xml" -Encoding UTF8
    Write-Host "  [!] GPP cpassword injecté dans SP-PasswordPolicy" -ForegroundColor Red
}

# ── 12. Weak password policy ─────────────────────────────
Write-Host "[12/28] Weak domain password policy..." -ForegroundColor Yellow
Set-ADDefaultDomainPasswordPolicy -Identity $DomainDNS `
    -MinPasswordLength 6 -PasswordHistoryCount 3 `
    -MaxPasswordAge "180.00:00:00" -MinPasswordAge "0.00:00:00" `
    -ComplexityEnabled $false -LockoutThreshold 0 `
    -ErrorAction SilentlyContinue
Write-Host "  [!] Min=6, no complexity, no lockout" -ForegroundColor Red

# ── 13. Stale accounts (>1 year) ─────────────────────────
Write-Host "[13/28] Stale accounts..." -ForegroundColor Yellow
@("mkt.content","mkt.social","rh.formation") | ForEach-Object {
    Set-ADUser $_ -Replace @{lastLogonTimestamp=([DateTime]::Now.AddDays(-400).ToFileTimeUtc())} `
        -ErrorAction SilentlyContinue
}
Write-Host "  [!] 3 comptes stale (>400 jours)" -ForegroundColor Red

# ── 14. SMBv1 activé ─────────────────────────────────────
Write-Host "[14/28] SMBv1 enabled..." -ForegroundColor Yellow
Set-SmbServerConfiguration -EnableSMB1Protocol $true -Force -ErrorAction SilentlyContinue
Write-Host "  [!] SMBv1 activé" -ForegroundColor Red

# ── 15. LDAP signing not required ────────────────────────
Write-Host "[15/28] LDAP signing not required..." -ForegroundColor Yellow
reg add "HKLM\SYSTEM\CurrentControlSet\Services\NTDS\Parameters" `
    /v "LDAPServerIntegrity" /t REG_DWORD /d 0 /f | Out-Null
Write-Host "  [!] LDAP signing désactivé" -ForegroundColor Red

# ── 16. Print Spooler actif sur DC ───────────────────────
Write-Host "[16/28] Print Spooler on DC..." -ForegroundColor Yellow
Set-Service -Name "Spooler" -StartupType Automatic -ErrorAction SilentlyContinue
Start-Service -Name "Spooler" -ErrorAction SilentlyContinue
Write-Host "  [!] Print Spooler actif sur DC" -ForegroundColor Red

# ── 17. Constrained delegation mal configurée ────────────
Write-Host "[17/28] Misconfigured constrained delegation..." -ForegroundColor Yellow
Set-ADUser "svc-web" -Add @{
    'msDS-AllowedToDelegateTo' = @("cifs/FILE01.$DomainDNS","cifs/FILE01")
} -ErrorAction SilentlyContinue
Write-Host "  [!] svc-web — constrained delegation to FILE01" -ForegroundColor Red

# ── 18. Schema Admins non vide ───────────────────────────
Write-Host "[18/28] Schema Admins not empty..." -ForegroundColor Yellow
Add-ADGroupMember "Schema Admins" -Members "admin.it" -ErrorAction SilentlyContinue
Write-Host "  [!] admin.it dans Schema Admins" -ForegroundColor Red

# ── 19. DnsAdmins abus ──────────────────────────────────
Write-Host "[19/28] DnsAdmins abuse..." -ForegroundColor Yellow
Add-ADGroupMember "DnsAdmins" -Members "sysadmin1" -ErrorAction SilentlyContinue
Write-Host "  [!] sysadmin1 dans DnsAdmins" -ForegroundColor Red

# ── 20. NTLMv1 autorisé ─────────────────────────────────
Write-Host "[20/28] NTLMv1 allowed..." -ForegroundColor Yellow
reg add "HKLM\SYSTEM\CurrentControlSet\Control\Lsa" `
    /v LmCompatibilityLevel /t REG_DWORD /d 1 /f | Out-Null
Write-Host "  [!] NTLMv1 autorisé (LmCompatibilityLevel=1)" -ForegroundColor Red

# ── 21. Guest account enabled ────────────────────────────
Write-Host "[21/28] Guest account..." -ForegroundColor Yellow
Enable-ADAccount -Identity "Guest" -ErrorAction SilentlyContinue
Write-Host "  [!] Compte Guest activé" -ForegroundColor Red

# ── 22. Duplicate passwords (même hash) ──────────────────
Write-Host "[22/28] Duplicate passwords..." -ForegroundColor Yellow
$samePwd = ConvertTo-SecureString "Summer2024!" -AsPlainText -Force
@("mkt.digital","mkt.analytics","mkt.design") | ForEach-Object {
    Set-ADAccountPassword -Identity $_ -Reset -NewPassword $samePwd -ErrorAction SilentlyContinue
}
Write-Host "  [!] 3 comptes avec le même mot de passe" -ForegroundColor Red

# ── 23. RBCD misconfiguration ────────────────────────────
Write-Host "[23/28] RBCD misconfiguration..." -ForegroundColor Yellow
$ws01 = Get-ADComputer "WS01" -ErrorAction SilentlyContinue
if ($ws01) {
    Set-ADComputer "FILE01" -PrincipalsAllowedToDelegateToAccount $ws01 -ErrorAction SilentlyContinue
    Write-Host "  [!] RBCD: WS01 → FILE01" -ForegroundColor Red
}

# ── 24. Dangerous ACL (GenericAll) ───────────────────────
Write-Host "[24/28] Dangerous ACL..." -ForegroundColor Yellow
$dacl = Get-Acl "AD:\CN=Domain Admins,CN=Users,$Domain"
$helpdesk = (Get-ADUser "helpdesk1").SID
$rule = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
    $helpdesk, "GenericAll", "Allow"
)
$dacl.AddAccessRule($rule)
Set-Acl "AD:\CN=Domain Admins,CN=Users,$Domain" $dacl -ErrorAction SilentlyContinue
Write-Host "  [!] helpdesk1 — GenericAll on Domain Admins" -ForegroundColor Red

# ── 25. Clear text password in description ───────────────
Write-Host "[25/28] Password in description..." -ForegroundColor Yellow
Set-ADUser "vendor.external2" -Description "Temp access - password: V3nd0r@2024!" -ErrorAction SilentlyContinue
Write-Host "  [!] vendor.external2 — password dans description" -ForegroundColor Red

# ── 26. Backup Operators abus ────────────────────────────
Write-Host "[26/28] Backup Operators abuse..." -ForegroundColor Yellow
Add-ADGroupMember "Backup Operators" -Members "svc-backup" -ErrorAction SilentlyContinue
Write-Host "  [!] svc-backup dans Backup Operators" -ForegroundColor Red

# ── 27. OS obsolète ──────────────────────────────────────
Write-Host "[27/28] Legacy OS simulation..." -ForegroundColor Yellow
try {
    New-ADComputer -Name "LEGACY-XP" -SamAccountName "LEGACY-XP$" `
        -OperatingSystem "Windows XP Professional" -OperatingSystemVersion "5.1 (2600)" `
        -Path "OU=Workstations,OU=StarParrot-Lab,$Domain" -ErrorAction Stop
    New-ADComputer -Name "LEGACY-2003" -SamAccountName "LEGACY-2003$" `
        -OperatingSystem "Windows Server 2003" -OperatingSystemVersion "5.2 (3790)" `
        -Path "OU=Servers,OU=StarParrot-Lab,$Domain" -ErrorAction Stop
    Write-Host "  [!] 2 machines legacy (XP + 2003)" -ForegroundColor Red
} catch {
    Write-Host "  [=] Legacy machines already exist" -ForegroundColor Yellow
}

# ── 28. krbtgt password age ──────────────────────────────
Write-Host "[28/28] krbtgt old password..." -ForegroundColor Yellow
Write-Host "  [!] krbtgt — password jamais changé (par défaut)" -ForegroundColor Red

# ── Résumé ────────────────────────────────────────────────
Write-Host ""
Write-Host "=== 28 Misconfigurations Injectées ===" -ForegroundColor Red
Write-Host "  Toutes détectables par StarParrot" -ForegroundColor Cyan
Write-Host ""
Write-Host "Catégories couvertes :" -ForegroundColor Yellow
Write-Host "  - Password policy (6)"
Write-Host "  - Privileged access (5)"
Write-Host "  - Delegation (3)"
Write-Host "  - Kerberos (3)"
Write-Host "  - Protocol weakness (3)"
Write-Host "  - Stale/Legacy (3)"
Write-Host "  - ACL/Permissions (2)"
Write-Host "  - ADCS/GPO (2)"
Write-Host "  - Miscellaneous (1)"
