# 🔴 Misconfigurations Reference

Complete reference of all 28+ misconfigurations injected into the AD Security Lab.

## How Detection Works

Each misconfiguration maps to specific LDAP queries, event IDs, or configuration checks that audit tools use. This document shows what to look for.

---

## 1. Password Policy Issues

### Reversible Encryption
```ldap
(&(objectClass=user)(userAccountControl:1.2.840.113556.1.4.803:=128))
```
**Accounts**: `vendor.acme`, `rev.user1`–`rev.user5`

### Password Never Expires  
```ldap
(&(objectClass=user)(userAccountControl:1.2.840.113556.1.4.803:=65536))
```
**Accounts**: `svc-backup`, `svc-sql`, `vendor.contoso`, `admin.it`, `svc-legacy1`–`svc-legacy2`, `svc-batch`, `svc-report`, `svc-print`, `svc-app1`–`svc-vpn`

### PASSWD_NOTREQD
```ldap
(&(objectClass=user)(userAccountControl:1.2.840.113556.1.4.803:=32))
```
**Accounts**: `vendor.external1`, `nopass.user1`–`nopass.user5`

### Weak Domain Password Policy
```powershell
Get-ADDefaultDomainPasswordPolicy
# MinPasswordLength: 6, ComplexityEnabled: False, LockoutThreshold: 0
```

### Password in Description
```ldap
(&(objectClass=user)(description=*password*))
(&(objectClass=user)(description=*pwd*))
(&(objectClass=user)(description=*mdp*))
```
**Accounts**: `vendor.external2`, `desc.user1`–`desc.user5`

### Duplicate Passwords
Detectable via NTDS.dit hash extraction or tools like DSInternals:
```powershell
Get-ADReplAccount -All -Server DC01 | 
    Group-Object {$_.NTHash} | Where-Object {$_.Count -gt 1}
```

---

## 2. Kerberos Issues

### AS-REP Roastable (No Pre-Auth)
```ldap
(&(objectClass=user)(userAccountControl:1.2.840.113556.1.4.803:=4194304))
```
**Accounts**: `vendor.fabrikam`, `asrep.user1`–`asrep.user10`

### Kerberoastable (User SPNs)
```ldap
(&(objectClass=user)(servicePrincipalName=*)(!(objectClass=computer)))
```
**Accounts**: `svc-sql`, `svc-web`, `svc-app1`–`svc-vpn` (12 total)

### krbtgt Password Age
```powershell
Get-ADUser krbtgt -Properties PasswordLastSet | Select PasswordLastSet
```

---

## 3. Delegation Issues

### Unconstrained Delegation
```ldap
(&(objectClass=computer)(userAccountControl:1.2.840.113556.1.4.803:=524288))
```
**Computer**: `SQL01`

### Constrained Delegation
```ldap
(&(objectClass=*)(msDS-AllowedToDelegateTo=*))
```
**Account**: `svc-web` → `cifs/FILE01`

### Resource-Based Constrained Delegation (RBCD)
```ldap
(&(objectClass=computer)(msDS-AllowedToActOnBehalfOfOtherIdentity=*))
```
**Computer**: `FILE01` (allows `WS01`)

---

## 4. Privileged Access Issues

### AdminCount Orphans
```ldap
(&(objectClass=user)(adminCount=1)(!(memberOf=CN=Domain Admins,CN=Users,...)))
```
**Account**: `jean.dupont`

### Disabled Accounts in Privileged Groups
```powershell
Get-ADGroupMember "Domain Admins" -Recursive | 
    Get-ADUser | Where-Object {!$_.Enabled}
```
**Account**: `old.admin`

### Nested Group Escalation
```
GG-Level1-Users → GG-Level2-Power → GG-Level3-Admin → Domain Admins
```
Detectable by BloodHound or graph analysis.

### Schema Admins / Enterprise Admins Not Empty
```powershell
Get-ADGroupMember "Schema Admins"
Get-ADGroupMember "Enterprise Admins"  
```

---

## 5. Protocol Weaknesses

| Check | Registry Key | Expected | Lab Value |
|-------|-------------|----------|-----------|
| NTLMv1 | `HKLM\SYSTEM\CCS\Control\Lsa\LmCompatibilityLevel` | 5 | **1** |
| SMBv1 | `Get-SmbServerConfiguration` | False | **True** |
| LDAP Signing | `HKLM\SYSTEM\CCS\Services\NTDS\Parameters\LDAPServerIntegrity` | 2 | **0** |
| Print Spooler | `Get-Service Spooler` (on DC) | Disabled | **Running** |

---

## 6. Dangerous ACLs

| Principal | Target | Right | Risk |
|-----------|--------|-------|------|
| `helpdesk1` | Domain Admins | GenericAll | Full takeover |
| `support.t1` | Administrators | GenericWrite | Modify members |
| `sales.team1` | Account Operators | GenericAll | Create/modify accounts |
| `ctr.jones` | Enterprise Admins | WriteDacl | Grant self any permission |
| `intern.s1` | AdminSDHolder | WriteProperty | Persistent backdoor |

---

## 7. Event IDs to Monitor

| Event ID | Source | What It Detects |
|----------|--------|----------------|
| 4625 | Security | Failed logon |
| 4740 | Security | Account lockout |
| 4768 | Security | TGT request (AS-REP roast) |
| 4769 | Security | TGS request (Kerberoast) |
| 4672 | Security | Special privilege logon |
| 4728/4732 | Security | Group membership change |
| 4720/4726 | Security | Account created/deleted |
| 4688 | Security | Process creation (with cmd line) |
| 4104 | PowerShell | Script block logging |
| 5136 | Security | Directory service changes |
