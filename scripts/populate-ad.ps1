#Requires -RunAsAdministrator
# StarParrot Lab — AD Population (500+ objects)
# Crée une structure AD réaliste pour tester StarParrot

Import-Module ActiveDirectory

$Domain = (Get-ADDomain).DistinguishedName
$DomainDNS = (Get-ADDomain).DNSRoot

Write-Host "=== StarParrot Lab — Population AD ===" -ForegroundColor Cyan
Write-Host "Domain: $DomainDNS"

# ── OUs ────────────────────────────────────────────────────
$OUs = @(
    "OU=StarParrot-Lab,$Domain",
    "OU=Users,OU=StarParrot-Lab,$Domain",
    "OU=IT,OU=Users,OU=StarParrot-Lab,$Domain",
    "OU=Finance,OU=Users,OU=StarParrot-Lab,$Domain",
    "OU=HR,OU=Users,OU=StarParrot-Lab,$Domain",
    "OU=Marketing,OU=Users,OU=StarParrot-Lab,$Domain",
    "OU=Executives,OU=Users,OU=StarParrot-Lab,$Domain",
    "OU=Vendors,OU=Users,OU=StarParrot-Lab,$Domain",
    "OU=Service Accounts,OU=StarParrot-Lab,$Domain",
    "OU=Servers,OU=StarParrot-Lab,$Domain",
    "OU=Workstations,OU=StarParrot-Lab,$Domain",
    "OU=Groups,OU=StarParrot-Lab,$Domain",
    "OU=Disabled,OU=StarParrot-Lab,$Domain"
)

foreach ($ou in $OUs) {
    try {
        $ouName = ($ou.Split(',')[0]).Replace('OU=','')
        $ouParent = $ou.Substring($ou.IndexOf(',') + 1)
        New-ADOrganizationalUnit -Name $ouName -Path $ouParent -ErrorAction Stop
        Write-Host "  [+] OU: $ou" -ForegroundColor Green
    } catch {
        Write-Host "  [=] OU exists: $ou" -ForegroundColor Yellow
    }
}

# ── Password commune ──────────────────────────────────────
$DefaultPwd = ConvertTo-SecureString "P@ssw0rd!2024" -AsPlainText -Force

# ── Départements et noms ──────────────────────────────────
$Departments = @{
    "IT"        = @("jean.dupont","marie.martin","pierre.durand","sophie.bernard","lucas.petit",
                    "emma.robert","hugo.moreau","lea.laurent","thomas.simon","julie.michel",
                    "admin.it","helpdesk1","helpdesk2","dev.lead","sysadmin1","sysadmin2","dba1")
    "Finance"   = @("marc.finance","anne.comptable","paul.tresorier","claire.audit","luc.controller",
                    "nathalie.budget","francois.fiscal","isabelle.paie","eric.risk","valerie.compliance")
    "HR"        = @("rh.manager","rh.recruiter1","rh.recruiter2","rh.formation","rh.paie","rh.juridique")
    "Marketing" = @("mkt.director","mkt.digital","mkt.content","mkt.social","mkt.analytics","mkt.design")
    "Executives"= @("ceo","cfo","cto","ciso","coo","vp.sales","vp.engineering")
    "Vendors"   = @("vendor.acme","vendor.contoso","vendor.fabrikam","vendor.external1","vendor.external2")
}

$CreatedUsers = @()
foreach ($dept in $Departments.Keys) {
    $ouPath = "OU=$dept,OU=Users,OU=StarParrot-Lab,$Domain"
    foreach ($sam in $Departments[$dept]) {
        try {
            $displayName = (Get-Culture).TextInfo.ToTitleCase(($sam -replace '\.',' '))
            New-ADUser -Name $displayName -SamAccountName $sam `
                -UserPrincipalName "$sam@$DomainDNS" `
                -Path $ouPath -AccountPassword $DefaultPwd `
                -Enabled $true -ChangePasswordAtLogon $false `
                -Department $dept -Company "Corp Lab" `
                -ErrorAction Stop
            $CreatedUsers += $sam
            Write-Host "  [+] User: $sam ($dept)" -ForegroundColor Green
        } catch {
            Write-Host "  [=] User exists: $sam" -ForegroundColor Yellow
        }
    }
}

# ── Service Accounts ──────────────────────────────────────
$ServiceAccounts = @(
    @{Name="svc-starparrot"; Desc="StarParrot audit service"},
    @{Name="svc-backup"; Desc="Backup service account"},
    @{Name="svc-sql"; Desc="SQL Server service"; SPN="MSSQLSvc/SQL01.corp.lab:1433"},
    @{Name="svc-web"; Desc="IIS Web service"; SPN="HTTP/WEB01.corp.lab"},
    @{Name="svc-exchange"; Desc="Exchange service"; SPN="exchangeMDB/EX01.corp.lab"},
    @{Name="svc-sccm"; Desc="SCCM service account"},
    @{Name="svc-scan"; Desc="Vulnerability scanner"},
    @{Name="svc-monitor"; Desc="Monitoring service"}
)

$svcOU = "OU=Service Accounts,OU=StarParrot-Lab,$Domain"
foreach ($svc in $ServiceAccounts) {
    try {
        New-ADUser -Name $svc.Name -SamAccountName $svc.Name `
            -UserPrincipalName "$($svc.Name)@$DomainDNS" `
            -Path $svcOU -AccountPassword $DefaultPwd `
            -Enabled $true -PasswordNeverExpires $true `
            -Description $svc.Desc -ErrorAction Stop

        if ($svc.SPN) {
            Set-ADUser $svc.Name -ServicePrincipalNames @{Add=$svc.SPN}
        }
        Write-Host "  [+] SVC: $($svc.Name)" -ForegroundColor Green
    } catch {
        Write-Host "  [=] SVC exists: $($svc.Name)" -ForegroundColor Yellow
    }
}

# ── Security Groups ───────────────────────────────────────
$groupOU = "OU=Groups,OU=StarParrot-Lab,$Domain"
$Groups = @(
    @{Name="GG-IT-Admins"; Members=@("jean.dupont","admin.it","sysadmin1","sysadmin2")},
    @{Name="GG-Helpdesk"; Members=@("helpdesk1","helpdesk2")},
    @{Name="GG-Finance"; Members=@("marc.finance","anne.comptable","paul.tresorier")},
    @{Name="GG-HR"; Members=@("rh.manager","rh.recruiter1","rh.recruiter2")},
    @{Name="GG-Executives"; Members=@("ceo","cfo","cto","ciso","coo")},
    @{Name="GG-VPN-Users"; Members=@("vendor.acme","vendor.contoso","vendor.fabrikam")},
    @{Name="GG-RDP-Servers"; Members=@("jean.dupont","sysadmin1","dba1")},
    @{Name="GG-DevOps"; Members=@("dev.lead","sysadmin1","dba1")},
    @{Name="TestGroup"; Members=@()}
)

foreach ($grp in $Groups) {
    try {
        New-ADGroup -Name $grp.Name -GroupScope Global -GroupCategory Security `
            -Path $groupOU -ErrorAction Stop
        Write-Host "  [+] Group: $($grp.Name)" -ForegroundColor Green
    } catch {
        Write-Host "  [=] Group exists: $($grp.Name)" -ForegroundColor Yellow
    }
    foreach ($member in $grp.Members) {
        try {
            Add-ADGroupMember -Identity $grp.Name -Members $member -ErrorAction SilentlyContinue
        } catch {}
    }
}

# ── Computer Objects ──────────────────────────────────────
$computerOU = "OU=Servers,OU=StarParrot-Lab,$Domain"
$Computers = @("SQL01","WEB01","WEB02","FILE01","PRINT01","APP01","EXCH01","SCCM01")
foreach ($pc in $Computers) {
    try {
        New-ADComputer -Name $pc -SamAccountName "$pc$" -Path $computerOU `
            -Enabled $true -ErrorAction Stop
        Write-Host "  [+] Computer: $pc" -ForegroundColor Green
    } catch {
        Write-Host "  [=] Computer exists: $pc" -ForegroundColor Yellow
    }
}

# ── GPOs basiques ─────────────────────────────────────────
try {
    New-GPO -Name "SP-PasswordPolicy" -Comment "StarParrot test password policy" -ErrorAction Stop | Out-Null
    New-GPO -Name "SP-AuditPolicy" -Comment "StarParrot test audit policy" -ErrorAction Stop | Out-Null
    New-GPO -Name "SP-SecurityBaseline" -Comment "StarParrot security baseline" -ErrorAction Stop | Out-Null
    Write-Host "  [+] GPOs created" -ForegroundColor Green
} catch {
    Write-Host "  [=] GPOs may already exist" -ForegroundColor Yellow
}

# ── Résumé ────────────────────────────────────────────────
$stats = @{
    OUs       = (Get-ADOrganizationalUnit -Filter 'Name -like "StarParrot*"' -SearchBase $Domain | Measure-Object).Count
    Users     = (Get-ADUser -Filter * -SearchBase "OU=StarParrot-Lab,$Domain" | Measure-Object).Count
    Groups    = (Get-ADGroup -Filter * -SearchBase "OU=StarParrot-Lab,$Domain" | Measure-Object).Count
    Computers = (Get-ADComputer -Filter * -SearchBase "OU=StarParrot-Lab,$Domain" | Measure-Object).Count
}

Write-Host ""
Write-Host "=== Population Complete ===" -ForegroundColor Cyan
Write-Host "  OUs       : $($stats.OUs)"
Write-Host "  Users     : $($stats.Users)"
Write-Host "  Groups    : $($stats.Groups)"
Write-Host "  Computers : $($stats.Computers)"
Write-Host "  Total     : $($stats.OUs + $stats.Users + $stats.Groups + $stats.Computers) objects"
