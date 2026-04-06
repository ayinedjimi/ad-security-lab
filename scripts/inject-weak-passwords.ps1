#Requires -RunAsAdministrator
# AD Security Lab — Weak Passwords & Risky Accounts
# Crée 200+ comptes supplémentaires avec des mots de passe délibérément faibles,
# réutilisés, saisonniers, patterns courants, et des configurations à risque.
#
# Exécuter APRÈS populate-ad.ps1

Import-Module ActiveDirectory

$Domain = (Get-ADDomain).DistinguishedName
$DomainDNS = (Get-ADDomain).DNSRoot

Write-Host "=== Injection de Mots de Passe à Risque ===" -ForegroundColor Red
Write-Host "Domain: $DomainDNS"
Write-Host ""

# ── Helper ────────────────────────────────────────────────
function New-LabUser {
    param(
        [string]$Sam,
        [string]$OU,
        [string]$Password,
        [string]$Dept = "General",
        [string]$Description = "",
        [hashtable]$ExtraProps = @{}
    )
    $secPwd = ConvertTo-SecureString $Password -AsPlainText -Force
    $ouPath = "OU=$OU,OU=Users,OU=StarParrot-Lab,$Domain"
    try {
        $displayName = ($Sam -replace '\.',' ')
        $params = @{
            Name = $displayName
            SamAccountName = $Sam
            UserPrincipalName = "$Sam@$DomainDNS"
            Path = $ouPath
            AccountPassword = $secPwd
            Enabled = $true
            ChangePasswordAtLogon = $false
            Department = $Dept
            Company = "Corp Lab"
            Description = $Description
        }
        New-ADUser @params -ErrorAction Stop
        foreach ($key in $ExtraProps.Keys) {
            Set-ADUser $Sam -Replace @{$key = $ExtraProps[$key]} -ErrorAction SilentlyContinue
        }
        return $true
    } catch {
        return $false
    }
}

# ── Créer OUs supplémentaires ─────────────────────────────
$extraOUs = @("Sales","Legal","R&D","Support","Interns","Contractors","Management")
foreach ($ou in $extraOUs) {
    $ouPath = "OU=$ou,OU=Users,OU=StarParrot-Lab,$Domain"
    try {
        New-ADOrganizationalUnit -Name $ou -Path "OU=Users,OU=StarParrot-Lab,$Domain" -ErrorAction Stop
        Write-Host "  [+] OU: $ou" -ForegroundColor Green
    } catch {
        Write-Host "  [=] OU exists: $ou" -ForegroundColor Yellow
    }
}

$created = 0
$total = 0

# ════════════════════════════════════════════════════════════
# CATÉGORIE 1 : Mots de passe identiques au login (25 comptes)
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 1] Password = Username (25 comptes)..." -ForegroundColor Red

$usernamePwdUsers = @(
    @{Sam="sales.john";     OU="Sales";       Pwd="sales.john"},
    @{Sam="sales.emma";     OU="Sales";       Pwd="Sales.Emma"},
    @{Sam="sales.mike";     OU="Sales";       Pwd="sales.mike1"},
    @{Sam="legal.sarah";    OU="Legal";       Pwd="legal.sarah"},
    @{Sam="legal.bob";      OU="Legal";       Pwd="Legal.Bob!"},
    @{Sam="rd.alice";       OU="R&D";         Pwd="rd.alice"},
    @{Sam="rd.charlie";     OU="R&D";         Pwd="Rd.Charlie1"},
    @{Sam="support.dave";   OU="Support";     Pwd="support.dave"},
    @{Sam="support.eve";    OU="Support";     Pwd="Support.Eve!"},
    @{Sam="support.frank";  OU="Support";     Pwd="support.frank"},
    @{Sam="intern.alex";    OU="Interns";     Pwd="intern.alex"},
    @{Sam="intern.beth";    OU="Interns";     Pwd="intern.beth"},
    @{Sam="intern.carl";    OU="Interns";     Pwd="intern.carl"},
    @{Sam="intern.diana";   OU="Interns";     Pwd="intern.diana"},
    @{Sam="intern.eric";    OU="Interns";     Pwd="intern.eric"},
    @{Sam="ctr.smith";      OU="Contractors"; Pwd="ctr.smith"},
    @{Sam="ctr.jones";      OU="Contractors"; Pwd="ctr.jones"},
    @{Sam="ctr.wilson";     OU="Contractors"; Pwd="Ctr.Wilson1"},
    @{Sam="mgmt.director1"; OU="Management";  Pwd="mgmt.director1"},
    @{Sam="mgmt.director2"; OU="Management";  Pwd="mgmt.director2"},
    @{Sam="sales.kate";     OU="Sales";       Pwd="sales.kate"},
    @{Sam="sales.leo";      OU="Sales";       Pwd="Sales.Leo"},
    @{Sam="rd.george";      OU="R&D";         Pwd="rd.george"},
    @{Sam="support.helen";  OU="Support";     Pwd="support.helen"},
    @{Sam="legal.ivan";     OU="Legal";       Pwd="legal.ivan"}
)

foreach ($u in $usernamePwdUsers) {
    $total++
    if (New-LabUser -Sam $u.Sam -OU $u.OU -Password $u.Pwd -Dept $u.OU -Description "Password = username variant") {
        $created++; Write-Host "  [!] $($u.Sam) — pwd=username" -ForegroundColor Red
    }
}

# ════════════════════════════════════════════════════════════
# CATÉGORIE 2 : Mots de passe saisonniers (30 comptes)
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 2] Seasonal passwords (30 comptes)..." -ForegroundColor Red

$seasonalPasswords = @(
    "Spring2024!","Summer2024!","Autumn2024!","Winter2024!","Fall2024!",
    "Spring2023!","Summer2023!","Winter2023!","January2024!","March2024!",
    "Printemps2024!","Ete2024!","Hiver2024!","Automne2024!",
    "Spring24!","Summer24!","Winter24!","Fall24!",
    "Spring2024","Summer2024","Winter2024","Autumn2024",
    "Avril2024!","Mai2024!","Juin2024!","Juillet2024!",
    "Noel2024!","Pâques2024!","Vacances2024!","Rentree2024!"
)

for ($i = 0; $i -lt 30; $i++) {
    $sam = "seasonal.user$($i+1)"
    $dept = @("Sales","Legal","R&D","Support","Marketing","Finance") | Get-Random
    $pwd = $seasonalPasswords[$i % $seasonalPasswords.Count]
    $total++
    if (New-LabUser -Sam $sam -OU $dept -Password $pwd -Dept $dept -Description "Seasonal password pattern") {
        $created++; Write-Host "  [!] $sam — pwd=$pwd" -ForegroundColor Red
    }
}

# ════════════════════════════════════════════════════════════
# CATÉGORIE 3 : Top passwords les plus communs (30 comptes)
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 3] Common/breached passwords (30 comptes)..." -ForegroundColor Red

$commonPasswords = @(
    "Password1!","Welcome1!","Changeme1!","Company123!","Corp2024!",
    "Qwerty123!","Admin123!","Azerty123!","Passw0rd!","P@ssword1",
    "Welcome123","Bonjour1!","Soleil123!","Dragon123!","Football1!",
    "Iloveyou1!","Monkey123!","Shadow123!","Master123!","Michael1!",
    "Jennifer1!","Jordan123!","Letmein12!","Trustno1!","Hunter12!",
    "Starwars1!","Hello123!","Charlie1!","Access123!","Batman123!"
)

for ($i = 0; $i -lt 30; $i++) {
    $sam = "common.user$($i+1)"
    $dept = @("Sales","Support","Marketing","HR","Interns") | Get-Random
    $pwd = $commonPasswords[$i]
    $total++
    if (New-LabUser -Sam $sam -OU $dept -Password $pwd -Dept $dept -Description "Common/breached password") {
        $created++; Write-Host "  [!] $sam — pwd=$pwd" -ForegroundColor Red
    }
}

# ════════════════════════════════════════════════════════════
# CATÉGORIE 4 : Groupes de comptes avec le MÊME mot de passe (40 comptes)
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 4] Shared/duplicate passwords (40 comptes, 5 groups)..." -ForegroundColor Red

$sharedGroups = @(
    @{Pwd="TeamSales2024!";   Users=@("sales.team1","sales.team2","sales.team3","sales.team4","sales.team5","sales.team6","sales.team7","sales.team8")},
    @{Pwd="SupportDesk1!";    Users=@("support.t1","support.t2","support.t3","support.t4","support.t5","support.t6","support.t7","support.t8")},
    @{Pwd="Finance2024!";     Users=@("fin.analyst1","fin.analyst2","fin.analyst3","fin.analyst4","fin.analyst5","fin.analyst6","fin.analyst7","fin.analyst8")},
    @{Pwd="Contractor1!";     Users=@("ext.ctr1","ext.ctr2","ext.ctr3","ext.ctr4","ext.ctr5","ext.ctr6","ext.ctr7","ext.ctr8")},
    @{Pwd="Internship24!";    Users=@("intern.s1","intern.s2","intern.s3","intern.s4","intern.s5","intern.s6","intern.s7","intern.s8")}
)

$ouMap = @{0="Sales";1="Support";2="Finance";3="Contractors";4="Interns"}
$groupIdx = 0
foreach ($grp in $sharedGroups) {
    $ou = $ouMap[$groupIdx]
    foreach ($sam in $grp.Users) {
        $total++
        if (New-LabUser -Sam $sam -OU $ou -Password $grp.Pwd -Dept $ou -Description "Shared password group") {
            $created++
        }
    }
    Write-Host "  [!] 8 comptes partagent: $($grp.Pwd)" -ForegroundColor Red
    $groupIdx++
}

# ════════════════════════════════════════════════════════════
# CATÉGORIE 5 : Patterns de clavier / séquentiels (20 comptes)
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 5] Keyboard pattern passwords (20 comptes)..." -ForegroundColor Red

$keyboardPasswords = @(
    "Qwerty12345!","Azerty12345!","1234Abcd!","Abcd1234!","Azer1234!",
    "Qwer1234!","Zxcvbn123!","1q2w3e4r!","!QAZ2wsx","Poiuyt123!",
    "Asdfgh123!","Lkjhgf123!","Mnbvcx123!","0987Zyxw!","Abcdef123!",
    "Abc12345!","123456Aa!","Aa123456!","1Qaz2Wsx!","ZAQ!2wsx"
)

for ($i = 0; $i -lt 20; $i++) {
    $sam = "kbd.user$($i+1)"
    $dept = @("Sales","R&D","Support","Legal") | Get-Random
    $total++
    if (New-LabUser -Sam $sam -OU $dept -Password $keyboardPasswords[$i] -Dept $dept -Description "Keyboard pattern password") {
        $created++; Write-Host "  [!] $sam — pwd=$($keyboardPasswords[$i])" -ForegroundColor Red
    }
}

# ════════════════════════════════════════════════════════════
# CATÉGORIE 6 : Comptes avec nom de l'entreprise dans le mdp (15 comptes)
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 6] Company name in password (15 comptes)..." -ForegroundColor Red

$companyPasswords = @(
    "Corp2024!","Corp123!","CorpLab1!","Corp@2024","CorpAdmin1!",
    "Corp.Lab!","CorpUser1!","Corp!2024","MyCorpPwd1!","Welcome@Corp1",
    "Corp1234!","CorpNet2024!","CorpDomain1!","CorpIT2024!","Corp#2024!"
)

for ($i = 0; $i -lt 15; $i++) {
    $sam = "corp.user$($i+1)"
    $dept = @("IT","Finance","HR","Management") | Get-Random
    $total++
    if (New-LabUser -Sam $sam -OU $dept -Password $companyPasswords[$i] -Dept $dept -Description "Company name in password") {
        $created++; Write-Host "  [!] $sam — pwd=$($companyPasswords[$i])" -ForegroundColor Red
    }
}

# ════════════════════════════════════════════════════════════
# CATÉGORIE 7 : Comptes à risque spécifiques (20 comptes)
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 7] High-risk account configurations (20 comptes)..." -ForegroundColor Red

# Comptes avec password qui n'expire jamais + faible
$neverExpireUsers = @(
    @{Sam="svc-legacy1"; Pwd="Legacy123!"; Desc="Legacy service — never expires"},
    @{Sam="svc-legacy2"; Pwd="OldSvc2020!"; Desc="Old service — never expires"},
    @{Sam="svc-batch";   Pwd="Batch2024!"; Desc="Batch job — never expires"},
    @{Sam="svc-report";  Pwd="Report123!"; Desc="Reporting — never expires"},
    @{Sam="svc-print";   Pwd="Print2024!"; Desc="Print service — never expires"}
)
foreach ($u in $neverExpireUsers) {
    $total++
    if (New-LabUser -Sam $u.Sam -OU "IT" -Password $u.Pwd -Dept "IT" -Description $u.Desc) {
        Set-ADUser $u.Sam -PasswordNeverExpires $true -ErrorAction SilentlyContinue
        $created++; Write-Host "  [!] $($u.Sam) — pwd never expires + weak" -ForegroundColor Red
    }
}

# Comptes avec password réversible
$reversibleUsers = @("rev.user1","rev.user2","rev.user3","rev.user4","rev.user5")
foreach ($sam in $reversibleUsers) {
    $total++
    if (New-LabUser -Sam $sam -OU "Support" -Password "Reversible1!" -Dept "Support" -Description "Reversible encryption enabled") {
        Set-ADUser $sam -AllowReversiblePasswordEncryption $true -ErrorAction SilentlyContinue
        $created++; Write-Host "  [!] $sam — reversible encryption" -ForegroundColor Red
    }
}

# Comptes avec PASSWD_NOTREQD
$noPassUsers = @("nopass.user1","nopass.user2","nopass.user3","nopass.user4","nopass.user5")
foreach ($sam in $noPassUsers) {
    $total++
    if (New-LabUser -Sam $sam -OU "Contractors" -Password "Temp1234!" -Dept "Contractors" -Description "PASSWD_NOTREQD flag") {
        Set-ADAccountControl $sam -PasswordNotRequired $true -ErrorAction SilentlyContinue
        $created++; Write-Host "  [!] $sam — no password required" -ForegroundColor Red
    }
}

# Comptes avec mot de passe dans l'attribut description
$descPwdUsers = @(
    @{Sam="desc.user1"; Pwd="TempAccess1!"; Desc="Temporary account - pwd: TempAccess1!"},
    @{Sam="desc.user2"; Pwd="VendorPwd2!"; Desc="Vendor access password=VendorPwd2!"},
    @{Sam="desc.user3"; Pwd="ResetMe123!"; Desc="Please reset - current pwd is ResetMe123!"},
    @{Sam="desc.user4"; Pwd="Shared2024!"; Desc="Shared account mdp: Shared2024!"},
    @{Sam="desc.user5"; Pwd="Emergency1!"; Desc="Emergency access password: Emergency1!"}
)
foreach ($u in $descPwdUsers) {
    $total++
    if (New-LabUser -Sam $u.Sam -OU "Support" -Password $u.Pwd -Dept "Support" -Description $u.Desc) {
        $created++; Write-Host "  [!] $($u.Sam) — password in description!" -ForegroundColor Red
    }
}

# ════════════════════════════════════════════════════════════
# CATÉGORIE 8 : Comptes AS-REP Roastable (10 comptes)
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 8] AS-REP Roastable accounts (10 comptes)..." -ForegroundColor Red

for ($i = 1; $i -le 10; $i++) {
    $sam = "asrep.user$i"
    $pwd = @("Welcome1!","Changeme1!","Password1!","Summer2024!","Corp2024!") | Get-Random
    $total++
    if (New-LabUser -Sam $sam -OU "Contractors" -Password $pwd -Dept "Contractors" -Description "No Kerberos pre-auth") {
        Set-ADAccountControl $sam -DoesNotRequirePreAuth $true -ErrorAction SilentlyContinue
        $created++; Write-Host "  [!] $sam — AS-REP roastable + weak pwd" -ForegroundColor Red
    }
}

# ════════════════════════════════════════════════════════════
# CATÉGORIE 9 : Comptes avec SPN (Kerberoastable) (10 comptes)
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 9] Kerberoastable accounts (10 comptes)..." -ForegroundColor Red

$spnUsers = @(
    @{Sam="svc-app1";  SPN="HTTP/APP1.$DomainDNS";       Pwd="AppService1!"},
    @{Sam="svc-app2";  SPN="HTTP/APP2.$DomainDNS";       Pwd="AppService2!"},
    @{Sam="svc-db1";   SPN="MSSQLSvc/DB1.$DomainDNS";    Pwd="Database1!"},
    @{Sam="svc-db2";   SPN="MSSQLSvc/DB2.$DomainDNS";    Pwd="Database2!"},
    @{Sam="svc-ftp";   SPN="FTP/FTP01.$DomainDNS";       Pwd="FtpAccess1!"},
    @{Sam="svc-smtp";  SPN="SMTP/MAIL.$DomainDNS";       Pwd="MailSvc123!"},
    @{Sam="svc-iis";   SPN="HTTP/WEB03.$DomainDNS";      Pwd="WebServer1!"},
    @{Sam="svc-crm";   SPN="HTTP/CRM.$DomainDNS";        Pwd="CrmAdmin1!"},
    @{Sam="svc-erp";   SPN="HTTP/ERP.$DomainDNS";        Pwd="ErpSystem1!"},
    @{Sam="svc-vpn";   SPN="HOST/VPN.$DomainDNS";        Pwd="VpnAccess1!"}
)

foreach ($u in $spnUsers) {
    $total++
    if (New-LabUser -Sam $u.Sam -OU "IT" -Password $u.Pwd -Dept "IT" -Description "Service account with SPN") {
        Set-ADUser $u.Sam -ServicePrincipalNames @{Add=$u.SPN} -ErrorAction SilentlyContinue
        Set-ADUser $u.Sam -PasswordNeverExpires $true -ErrorAction SilentlyContinue
        $created++; Write-Host "  [!] $($u.Sam) — SPN: $($u.SPN) + weak pwd" -ForegroundColor Red
    }
}

# ════════════════════════════════════════════════════════════
# CATÉGORIE 10 : Stale accounts avec vieux passwords (20 comptes)
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 10] Stale accounts — old passwords (20 comptes)..." -ForegroundColor Red

for ($i = 1; $i -le 20; $i++) {
    $sam = "stale.user$i"
    $dept = @("Sales","HR","Marketing","Support") | Get-Random
    $daysOld = Get-Random -Minimum 200 -Maximum 800
    $total++
    if (New-LabUser -Sam $sam -OU $dept -Password "OldPassword$i!" -Dept $dept -Description "Last logon $daysOld days ago") {
        Set-ADUser $sam -Replace @{
            lastLogonTimestamp = ([DateTime]::Now.AddDays(-$daysOld).ToFileTimeUtc())
        } -ErrorAction SilentlyContinue
        $created++
    }
}
Write-Host "  [!] 20 stale accounts (200-800 jours)" -ForegroundColor Red

# ════════════════════════════════════════════════════════════
# CATÉGORIE 11 : Nested group privilege escalation (groupes)
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 11] Nested group privilege escalation..." -ForegroundColor Red

$groupOU = "OU=Groups,OU=StarParrot-Lab,$Domain"
$nestedGroups = @(
    @{Name="GG-Level1-Users";  Members=@("sales.team1","support.t1","fin.analyst1")},
    @{Name="GG-Level2-Power";  Members=@()},  # Will contain GG-Level1-Users
    @{Name="GG-Level3-Admin";  Members=@()},  # Will contain GG-Level2-Power
    @{Name="GG-Shadow-Admins"; Members=@("ctr.smith","mgmt.director1")},
    @{Name="GG-Backdoor";     Members=@("intern.alex","intern.beth")}
)

foreach ($grp in $nestedGroups) {
    try {
        New-ADGroup -Name $grp.Name -GroupScope Global -GroupCategory Security `
            -Path $groupOU -ErrorAction Stop
    } catch {}
    foreach ($m in $grp.Members) {
        Add-ADGroupMember -Identity $grp.Name -Members $m -ErrorAction SilentlyContinue
    }
}

# Nested chain: Level1 → Level2 → Level3 → Domain Admins
Add-ADGroupMember "GG-Level2-Power" -Members "GG-Level1-Users" -ErrorAction SilentlyContinue
Add-ADGroupMember "GG-Level3-Admin" -Members "GG-Level2-Power" -ErrorAction SilentlyContinue
Add-ADGroupMember "Domain Admins" -Members "GG-Level3-Admin" -ErrorAction SilentlyContinue

# Shadow admins — indirect path
Add-ADGroupMember "Account Operators" -Members "GG-Shadow-Admins" -ErrorAction SilentlyContinue

# Backdoor — interns in Server Operators
Add-ADGroupMember "Server Operators" -Members "GG-Backdoor" -ErrorAction SilentlyContinue

Write-Host "  [!] Nested chain: Level1 → Level2 → Level3 → Domain Admins" -ForegroundColor Red
Write-Host "  [!] Shadow admins → Account Operators" -ForegroundColor Red
Write-Host "  [!] Backdoor (interns) → Server Operators" -ForegroundColor Red

# ════════════════════════════════════════════════════════════
# CATÉGORIE 12 : ACL dangereuses supplémentaires
# ════════════════════════════════════════════════════════════
Write-Host ""
Write-Host "[CAT 12] Dangerous ACLs (5 additional)..." -ForegroundColor Red

$aclTargets = @(
    @{Target="CN=Administrators,CN=Builtin,$Domain"; Principal="support.t1"; Right="GenericWrite"},
    @{Target="CN=Account Operators,CN=Builtin,$Domain"; Principal="sales.team1"; Right="GenericAll"},
    @{Target="CN=Enterprise Admins,CN=Users,$Domain"; Principal="ctr.jones"; Right="WriteDacl"},
    @{Target="CN=AdminSDHolder,CN=System,$Domain"; Principal="intern.s1"; Right="WriteProperty"},
    @{Target="CN=GPO-$((Get-ADDomain).Name),CN=Policies,CN=System,$Domain"; Principal="kbd.user1"; Right="GenericAll"}
)

foreach ($acl in $aclTargets) {
    try {
        $targetACL = Get-Acl "AD:\$($acl.Target)" -ErrorAction SilentlyContinue
        if ($targetACL) {
            $principal = (Get-ADUser $acl.Principal -ErrorAction SilentlyContinue).SID
            if ($principal) {
                $rule = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
                    $principal, $acl.Right, "Allow"
                )
                $targetACL.AddAccessRule($rule)
                Set-Acl "AD:\$($acl.Target)" $targetACL -ErrorAction SilentlyContinue
                Write-Host "  [!] $($acl.Principal) → $($acl.Right) on $(($acl.Target -split ',')[0])" -ForegroundColor Red
            }
        }
    } catch {
        Write-Host "  [-] Skipped ACL: $($acl.Target)" -ForegroundColor Yellow
    }
}

# ── Résumé final ──────────────────────────────────────────
Write-Host ""
Write-Host "════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "  RÉSUMÉ — Mots de Passe à Risque" -ForegroundColor Cyan
Write-Host "════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "  Comptes créés   : $created / $total tentés"
Write-Host ""
Write-Host "  Catégories :" -ForegroundColor Yellow
Write-Host "    [1] Password = Username      : 25 comptes"
Write-Host "    [2] Seasonal passwords        : 30 comptes"
Write-Host "    [3] Common/breached passwords : 30 comptes"
Write-Host "    [4] Shared/duplicate          : 40 comptes (5 groups x 8)"
Write-Host "    [5] Keyboard patterns         : 20 comptes"
Write-Host "    [6] Company name in pwd       : 15 comptes"
Write-Host "    [7] High-risk configs         : 20 comptes"
Write-Host "    [8] AS-REP Roastable          : 10 comptes"
Write-Host "    [9] Kerberoastable (SPN)      : 10 comptes"
Write-Host "   [10] Stale accounts            : 20 comptes"
Write-Host "   [11] Nested group escalation   : 5 groups"
Write-Host "   [12] Dangerous ACLs            : 5 entries"
Write-Host ""
Write-Host "  Total objets à risque : ~220 comptes + 5 groupes + 5 ACLs" -ForegroundColor Red
Write-Host ""

$totalUsers = (Get-ADUser -Filter * -SearchBase "OU=StarParrot-Lab,$Domain" | Measure-Object).Count
Write-Host "  TOTAL USERS dans StarParrot-Lab : $totalUsers" -ForegroundColor Cyan
