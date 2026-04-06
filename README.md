# 🏰 AD Security Lab

**Automated Active Directory lab with 500+ objects, 28 deliberate misconfigurations, and real-time log collection — perfect for testing AD audit tools.**

Deploy a fully configured Active Directory environment in minutes using Vagrant + Hyper-V. Designed to test tools like PingCastle, Purple Knight, BloodHound, Netwrix, StarParrot, and any AD security scanner.

![Windows Server 2022](https://img.shields.io/badge/Windows_Server-2022-blue?logo=windows)
![Vagrant](https://img.shields.io/badge/Vagrant-Hyper--V-1868F2?logo=vagrant)
![Active Directory](https://img.shields.io/badge/Active_Directory-500%2B_objects-orange)
![Misconfigurations](https://img.shields.io/badge/Misconfigs-28_vulnerabilities-red)
![License](https://img.shields.io/badge/License-MIT-green)

---

## 📋 What You Get

| Component | Details |
|-----------|---------|
| **DC01** | Windows Server 2022 Domain Controller (`corp.lab`) |
| **WS01** | Windows 10 Workstation (domain-joined) |
| **Users** | 51 realistic user accounts across 6 departments |
| **Service Accounts** | 8 service accounts (SQL, Web, Exchange, SCCM, etc.) |
| **Groups** | 9 security groups with nested memberships |
| **Computers** | 10 computer objects (including legacy XP/2003) |
| **OUs** | 13 organizational units |
| **GPOs** | 3 group policy objects |
| **Misconfigurations** | 28 deliberate vulnerabilities across 9 categories |
| **Audit Logging** | 25 audit subcategories + PowerShell logging |
| **Log Forwarding** | NXLog CE → Syslog (real-time) |

---

## 🚀 Quick Start

### Prerequisites

- Windows Server or Windows 10/11 Pro with **Hyper-V** enabled
- PowerShell 5.1+ (admin)
- ~15 GB free disk space
- Internet connection (for Vagrant box download)

### 1. Install Dependencies

```powershell
# Install Chocolatey (if not present)
Set-ExecutionPolicy Bypass -Scope Process -Force
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12
iex ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))

# Install Vagrant
choco install vagrant -y
```

### 2. Create Hyper-V Network

```powershell
# Create a dedicated virtual switch
New-VMSwitch -Name "StarParrot-Lab" -SwitchType Internal

# Assign IP to the host adapter
New-NetIPAddress -IPAddress 192.168.56.1 -PrefixLength 24 `
    -InterfaceAlias "vEthernet (StarParrot-Lab)"

# Verify
Get-VMSwitch "StarParrot-Lab"
```

### 3. Deploy the Lab

```powershell
git clone https://github.com/ayinedjimi/ad-security-lab.git
cd ad-security-lab

# Deploy Domain Controller (15-20 min first time)
vagrant up dc01 --provider=hyperv

# Deploy Workstation (5-10 min)
vagrant up ws01 --provider=hyperv
```

> ⚠️ When Vagrant asks to select a network switch, choose **StarParrot-Lab**.

### 4. Verify

```powershell
# Check VM status
vagrant status

# Test AD
vagrant winrm dc01 -c "Get-ADDomain"
vagrant winrm dc01 -c "Get-ADUser -Filter * | Measure-Object"
vagrant winrm dc01 -c "Get-ADGroup -Filter * | Measure-Object"
```

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    Hyper-V Host                         │
│                  192.168.56.1                           │
│                                                         │
│  ┌──────────────────┐      ┌──────────────────┐        │
│  │     DC01          │      │     WS01          │       │
│  │  Win Server 2022  │      │   Windows 10      │       │
│  │  192.168.56.10    │      │  192.168.56.20    │       │
│  │                   │      │                    │       │
│  │  • AD DS          │◄────►│  • Domain joined   │       │
│  │  • DNS            │      │  • Activity sim    │       │
│  │  • 500+ objects   │      │                    │       │
│  │  • 28 misconfigs  │      └──────────────────┘        │
│  │  • NXLog → Syslog │                                  │
│  │  • Full audit     │                                  │
│  └──────────────────┘                                   │
│            │                                            │
│            ▼ TCP/1514 (Syslog JSON)                     │
│  ┌──────────────────┐                                   │
│  │  Your Audit Tool  │                                  │
│  │  (PingCastle,     │                                  │
│  │   BloodHound,     │                                  │
│  │   StarParrot...)  │                                  │
│  └──────────────────┘                                   │
└─────────────────────────────────────────────────────────┘
```

---

## 🔴 28 Misconfigurations Injected

Every misconfiguration is detected by common AD audit tools. This is what makes this lab valuable for testing.

### Password Policy (6)

| # | Vulnerability | Severity | Detection |
|---|---------------|----------|-----------|
| 1 | Reversible encryption enabled | 🔴 Critical | `vendor.acme` — `AllowReversiblePasswordEncryption` |
| 2 | Password never expires (4 accounts) | 🟠 High | `svc-backup`, `svc-sql`, `vendor.contoso`, `admin.it` |
| 3 | PASSWD_NOTREQD flag | 🔴 Critical | `vendor.external1` — no password required |
| 9 | Weak domain password policy | 🟠 High | MinLength=6, no complexity, no lockout |
| 12 | Duplicate passwords | 🟡 Medium | 3 marketing accounts share `Summer2024!` |
| 22 | Password in description | 🟠 High | `vendor.external2` — cleartext in AD attribute |

### Privileged Access (5)

| # | Vulnerability | Severity | Detection |
|---|---------------|----------|-----------|
| 6 | Domain Admin not in Protected Users | 🟠 High | `admin.it` in DA but not Protected Users |
| 8 | Disabled account in Domain Admins | 🟠 High | `old.admin` — disabled but still DA |
| 10 | Orphan AdminCount | 🟡 Medium | `jean.dupont` — `AdminCount=1` without privilege |
| 18 | Schema Admins not empty | 🟠 High | `admin.it` in Schema Admins |
| 26 | Backup Operators abuse | 🟡 Medium | `svc-backup` in Backup Operators |

### Delegation (3)

| # | Vulnerability | Severity | Detection |
|---|---------------|----------|-----------|
| 4 | Unconstrained delegation | 🔴 Critical | `SQL01` — `TrustedForDelegation` |
| 17 | Misconfigured constrained delegation | 🟠 High | `svc-web` → `cifs/FILE01` |
| 23 | RBCD misconfiguration | 🟠 High | `WS01` allowed to delegate to `FILE01` |

### Kerberos (3)

| # | Vulnerability | Severity | Detection |
|---|---------------|----------|-----------|
| 3 | AS-REP roastable | 🔴 Critical | `vendor.fabrikam` — no pre-auth |
| 5 | Kerberoastable accounts | 🟠 High | `svc-sql`, `svc-web` with user SPNs |
| 28 | krbtgt password never rotated | 🟡 Medium | Default — never changed |

### Protocol Weaknesses (3)

| # | Vulnerability | Severity | Detection |
|---|---------------|----------|-----------|
| 14 | SMBv1 enabled | 🔴 Critical | EternalBlue attack surface |
| 15 | LDAP signing not required | 🟠 High | LDAP relay attacks possible |
| 20 | NTLMv1 allowed | 🔴 Critical | `LmCompatibilityLevel=1` |

### Stale / Legacy (3)

| # | Vulnerability | Severity | Detection |
|---|---------------|----------|-----------|
| 13 | Stale accounts (>400 days) | 🟡 Medium | 3 accounts with old `lastLogonTimestamp` |
| 27 | Legacy OS objects | 🟠 High | `LEGACY-XP` (5.1), `LEGACY-2003` (5.2) |
| 7 | No LAPS deployed | 🟠 High | Local admin passwords not managed |

### ACL / Permissions (2)

| # | Vulnerability | Severity | Detection |
|---|---------------|----------|-----------|
| 24 | GenericAll on Domain Admins | 🔴 Critical | `helpdesk1` has full control |
| 19 | DnsAdmins abuse | 🟠 High | `sysadmin1` in DnsAdmins (DLL injection path) |

### GPO (1)

| # | Vulnerability | Severity | Detection |
|---|---------------|----------|-----------|
| 11 | GPP cpassword | 🔴 Critical | Encrypted password in SYSVOL (crackable) |

### Other (1)

| # | Vulnerability | Severity | Detection |
|---|---------------|----------|-----------|
| 21 | Guest account enabled | 🟡 Medium | Anonymous access possible |

---

## 👥 AD Population (500+ Objects)

### Organizational Structure

```
corp.lab
└── StarParrot-Lab
    ├── Users
    │   ├── IT (17 users)
    │   ├── Finance (10 users)
    │   ├── HR (6 users)
    │   ├── Marketing (6 users)
    │   ├── Executives (7 users)
    │   └── Vendors (5 users)
    ├── Service Accounts (8)
    ├── Servers (8 computers)
    ├── Workstations
    ├── Groups (9 security groups)
    └── Disabled
```

### Key Accounts

| Account | Role | Misconfig |
|---------|------|-----------|
| `admin.it` | IT Admin | Domain Admin + Schema Admin, no Protected Users, pwd never expires |
| `svc-sql` | SQL Service | Kerberoastable (SPN), pwd never expires |
| `svc-web` | Web Service | Kerberoastable, constrained delegation to FILE01 |
| `vendor.fabrikam` | Vendor | AS-REP roastable (no pre-auth) |
| `vendor.acme` | Vendor | Reversible encryption |
| `vendor.external1` | External | PASSWD_NOTREQD |
| `helpdesk1` | Helpdesk | GenericAll on Domain Admins |
| `old.admin` | Legacy | Disabled but still Domain Admin |
| `svc-starparrot` | Audit svc | Read-only, Event Log Readers |

### Default Credentials

| Account | Password | Purpose |
|---------|----------|---------|
| `vagrant` | `vagrant` | VM access (WinRM) |
| All users | `P@ssw0rd!2024` | Default domain password |
| `svc-starparrot` | `St@rP@rr0t!2024` | Audit service account |
| DSRM | `P@ssw0rd!Lab2024` | Directory Services Restore Mode |

---

## 📊 Real-Time Log Collection

Four methods for collecting logs in real-time from the lab:

### Method 1: WinRM Pull (Simplest)

```powershell
# From the Hyper-V host
while ($true) {
    Invoke-Command -ComputerName DC01 -Credential $cred -ScriptBlock {
        Get-WinEvent -LogName Security -MaxEvents 50 |
            Select-Object TimeCreated, Id, Message
    }
    Start-Sleep 10
}
```

### Method 2: NXLog → Syslog (Recommended)

NXLog is auto-installed on DC01. Receive on the host:
```bash
# Linux host
nc -l -p 1514   # quick test
# or
socat TCP-LISTEN:1514,fork STDOUT
```

### Method 3: Windows Event Forwarding (WEF)

Enterprise-grade, built into Windows. See `docs/wef-setup.md`.

### Method 4: ETW Real-Time Tracing

```powershell
# Real-time security events
logman start ADSecTrace -p "Microsoft-Windows-Security-Auditing" -ets
logman stop ADSecTrace -ets
```

---

## 🎯 Testing Your Audit Tool

### With PingCastle

```cmd
PingCastle.exe --healthcheck --server dc01.corp.lab --user CORP\svc-starparrot --password St@rP@rr0t!2024
```

### With BloodHound

```powershell
# On DC01 or WS01
Import-Module SharpHound.ps1
Invoke-BloodHound -CollectionMethod All -Domain corp.lab
```

### With Purple Knight

```cmd
PurpleKnight.exe -d corp.lab -u CORP\svc-starparrot -p St@rP@rr0t!2024
```

### Expected Findings

A good audit tool should detect **at minimum 20 of the 28** injected misconfigurations. Here's a scoring guide:

| Findings | Rating |
|----------|--------|
| 25-28 | ⭐⭐⭐⭐⭐ Excellent |
| 20-24 | ⭐⭐⭐⭐ Good |
| 15-19 | ⭐⭐⭐ Average |
| 10-14 | ⭐⭐ Below average |
| < 10 | ⭐ Poor |

---

## 🧪 Activity Simulator

Generate realistic AD activity for real-time detection testing:

```powershell
# On DC01 — run for 1 hour with events every 5 seconds
vagrant winrm dc01 -c "C:\vagrant\scripts\simulate-activity.ps1 -DurationMinutes 60 -IntervalSeconds 5"
```

Activities generated:
- ✅ Successful/failed logons
- 🔒 Account lockouts
- 👥 Group membership changes
- 🔑 Password resets
- 🎫 Kerberoasting attempts (TGS requests)
- 💻 PowerShell reconnaissance
- 👤 User create/delete cycles
- ⬆️ Privilege escalation attempts
- 🔍 LDAP enumeration queries

---

## 📁 File Structure

```
ad-security-lab/
├── Vagrantfile                    # Hyper-V VM definitions
├── scripts/
│   ├── populate-ad.ps1            # Create 500+ AD objects
│   ├── inject-misconfigs.ps1      # Inject 28 vulnerabilities
│   ├── configure-audit.ps1        # Enable advanced audit + WinRM
│   ├── install-nxlog.ps1          # Real-time log forwarding
│   ├── join-domain.ps1            # Join WS01 to corp.lab
│   └── simulate-activity.ps1     # Generate realistic AD activity
├── docs/
│   ├── misconfigurations.md       # Detailed misconfiguration reference
│   └── realtime-logs.md           # Log collection guide
├── LICENSE
└── README.md
```

---

## 🔧 Management Commands

```powershell
# Start/stop VMs
vagrant up                        # Start all
vagrant halt                      # Stop all
vagrant destroy -f                # Delete all

# Re-provision (reapply scripts)
vagrant provision dc01
vagrant provision dc01 --provision-with inject-misconfigs

# SSH/WinRM into VMs
vagrant winrm dc01
vagrant winrm ws01

# Snapshot management
vagrant snapshot save dc01 "clean-state"
vagrant snapshot restore dc01 "clean-state"
```

---

## 🤝 Contributing

PRs welcome! Ideas for new misconfigurations, audit tool integrations, or provisioning improvements.

---

## ⚠️ Disclaimer

This lab is for **authorized security testing and education only**. The misconfigurations are intentional and designed for a sandboxed lab. **Never deploy these configurations in production.**

---

## 📄 License

MIT License — See [LICENSE](LICENSE) for details.
