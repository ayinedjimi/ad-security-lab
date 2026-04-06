#Requires -RunAsAdministrator
# StarParrot Lab — Simulate AD Activity
# Génère de l'activité réaliste pour tester la détection en temps réel

param(
    [int]$DurationMinutes = 60,
    [int]$IntervalSeconds = 5
)

Import-Module ActiveDirectory

$Domain = (Get-ADDomain).DistinguishedName
$DomainDNS = (Get-ADDomain).DNSRoot
$DefaultPwd = ConvertTo-SecureString "P@ssw0rd!2024" -AsPlainText -Force
$WrongPwd = ConvertTo-SecureString "WrongPassword123!" -AsPlainText -Force

Write-Host "=== Simulateur d'Activité AD ===" -ForegroundColor Cyan
Write-Host "  Durée : ${DurationMinutes} min | Intervalle : ${IntervalSeconds}s"
Write-Host "  Ctrl+C pour arrêter"
Write-Host ""

$endTime = (Get-Date).AddMinutes($DurationMinutes)
$iteration = 0
$activities = @(
    "logon_success",
    "logon_fail",
    "lockout",
    "group_change",
    "password_change",
    "kerberoast_attempt",
    "powershell_suspicious",
    "user_create_delete",
    "privilege_escalation",
    "ldap_query"
)

while ((Get-Date) -lt $endTime) {
    $iteration++
    $activity = $activities | Get-Random
    $timestamp = Get-Date -Format "HH:mm:ss"

    switch ($activity) {

        "logon_success" {
            $user = @("jean.dupont","marie.martin","admin.it","sysadmin1") | Get-Random
            Write-Host "[$timestamp] Logon OK : $user" -ForegroundColor Green
            # Simule un logon via LDAP bind
            try {
                $cred = New-Object PSCredential("$user@$DomainDNS", $DefaultPwd)
                $null = New-Object System.DirectoryServices.DirectoryEntry("LDAP://$DomainDNS", $cred.UserName, $cred.GetNetworkCredential().Password)
            } catch {}
        }

        "logon_fail" {
            $user = @("jean.dupont","helpdesk1","vendor.acme","ceo") | Get-Random
            Write-Host "[$timestamp] Logon FAIL : $user" -ForegroundColor Red
            try {
                $cred = New-Object PSCredential("$user@$DomainDNS", $WrongPwd)
                $null = New-Object System.DirectoryServices.DirectoryEntry("LDAP://$DomainDNS", $cred.UserName, $cred.GetNetworkCredential().Password)
            } catch {}
        }

        "lockout" {
            $user = @("vendor.contoso","mkt.digital","rh.recruiter1") | Get-Random
            Write-Host "[$timestamp] Lockout attempt : $user (5 fails)" -ForegroundColor Red
            for ($i = 0; $i -lt 5; $i++) {
                try {
                    $cred = New-Object PSCredential("$user@$DomainDNS", $WrongPwd)
                    $null = New-Object System.DirectoryServices.DirectoryEntry("LDAP://$DomainDNS", $cred.UserName, $cred.GetNetworkCredential().Password)
                } catch {}
                Start-Sleep -Milliseconds 200
            }
        }

        "group_change" {
            $user = @("jean.dupont","helpdesk2","dev.lead") | Get-Random
            $group = @("GG-IT-Admins","GG-RDP-Servers","GG-VPN-Users") | Get-Random
            $action = @("Add","Remove") | Get-Random
            Write-Host "[$timestamp] Group $action : $user → $group" -ForegroundColor Yellow
            try {
                if ($action -eq "Add") {
                    Add-ADGroupMember -Identity $group -Members $user -ErrorAction SilentlyContinue
                } else {
                    Remove-ADGroupMember -Identity $group -Members $user -Confirm:$false -ErrorAction SilentlyContinue
                }
            } catch {}
        }

        "password_change" {
            $user = @("marie.martin","lucas.petit","mkt.content") | Get-Random
            Write-Host "[$timestamp] Password change : $user" -ForegroundColor Yellow
            try {
                $newPwd = ConvertTo-SecureString "NewP@ss$(Get-Random -Max 9999)!" -AsPlainText -Force
                Set-ADAccountPassword -Identity $user -Reset -NewPassword $newPwd -ErrorAction SilentlyContinue
            } catch {}
        }

        "kerberoast_attempt" {
            Write-Host "[$timestamp] Kerberoast : TGS request for SPN accounts" -ForegroundColor Magenta
            try {
                # Request TGS tickets for service accounts (generates 4769 events)
                $spnUsers = Get-ADUser -Filter {ServicePrincipalName -ne "$null"} -Properties ServicePrincipalName -ErrorAction SilentlyContinue
                foreach ($u in $spnUsers) {
                    foreach ($spn in $u.ServicePrincipalName) {
                        try {
                            Add-Type -AssemblyName System.IdentityModel -ErrorAction SilentlyContinue
                            $null = New-Object System.IdentityModel.Tokens.KerberosRequestorSecurityToken -ArgumentList $spn -ErrorAction SilentlyContinue
                        } catch {}
                    }
                }
            } catch {}
        }

        "powershell_suspicious" {
            $commands = @(
                "Get-ADUser -Filter * -Properties *",
                "[System.DirectoryServices.ActiveDirectory.Domain]::GetCurrentDomain()",
                "Get-ADGroupMember 'Domain Admins' -Recursive",
                "Get-ADComputer -Filter * -Properties OperatingSystem",
                "Get-ADTrust -Filter *",
                "Get-ADObject -Filter {objectClass -eq 'trustedDomain'}",
                "nltest /domain_trusts /all_trusts",
                "Get-WmiObject -Class Win32_ComputerSystem"
            )
            $cmd = $commands | Get-Random
            Write-Host "[$timestamp] PowerShell recon : $cmd" -ForegroundColor Magenta
            try {
                Invoke-Expression $cmd 2>$null | Out-Null
            } catch {}
        }

        "user_create_delete" {
            $tempUser = "temp.user$(Get-Random -Max 999)"
            Write-Host "[$timestamp] Create+Delete user : $tempUser" -ForegroundColor Yellow
            try {
                New-ADUser -Name $tempUser -SamAccountName $tempUser `
                    -Path "OU=Users,OU=StarParrot-Lab,$Domain" `
                    -AccountPassword $DefaultPwd -Enabled $true -ErrorAction Stop
                Start-Sleep 1
                Remove-ADUser -Identity $tempUser -Confirm:$false -ErrorAction Stop
            } catch {}
        }

        "privilege_escalation" {
            $user = @("helpdesk1","dev.lead","mkt.director") | Get-Random
            $privGroup = @("Domain Admins","Enterprise Admins","Schema Admins") | Get-Random
            Write-Host "[$timestamp] Priv escalation attempt : $user → $privGroup" -ForegroundColor Red
            try {
                Add-ADGroupMember -Identity $privGroup -Members $user -ErrorAction SilentlyContinue
                Start-Sleep 2
                Remove-ADGroupMember -Identity $privGroup -Members $user -Confirm:$false -ErrorAction SilentlyContinue
            } catch {}
        }

        "ldap_query" {
            $queries = @(
                "(objectClass=computer)",
                "(objectCategory=person)",
                "(&(objectClass=user)(adminCount=1))",
                "(servicePrincipalName=*)",
                "(userAccountControl:1.2.840.113556.1.4.803:=8388608)"
            )
            $q = $queries | Get-Random
            Write-Host "[$timestamp] LDAP query : $q" -ForegroundColor Cyan
            try {
                $searcher = New-Object System.DirectoryServices.DirectorySearcher
                $searcher.Filter = $q
                $searcher.PageSize = 100
                $null = $searcher.FindAll()
            } catch {}
        }
    }

    $jitter = Get-Random -Minimum 1 -Maximum ($IntervalSeconds * 2)
    Start-Sleep -Seconds $jitter
}

Write-Host ""
Write-Host "=== Simulation terminée ===" -ForegroundColor Cyan
Write-Host "  $iteration activités générées en $DurationMinutes minutes"
