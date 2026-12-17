# Active Directory Home Lab

A Windows Server 2022 Active Directory environment built in VirtualBox to practice core IT support and sysadmin work: user and group management, Group Policy, file permissions, PowerShell automation, and troubleshooting.

## Environment

| Machine | OS | Role | IP |
|---|---|---|---|
| DC01 | Windows Server 2022 Standard (Evaluation) | Domain Controller, DNS | 192.168.10.10 |
| CLIENT01 | Windows 11 Enterprise (Evaluation) | Domain-joined workstation | 192.168.10.20 |

**Domain:** lab.local | **Hypervisor:** VirtualBox | **Network:** Internal network (`LabNet`, 192.168.10.0/24)

![Network diagram](Screenshots/01-network-diagram.png)

## What I Built

- Promoted a Windows Server 2022 VM to a domain controller running AD DS and DNS
- Designed an OU structure (Users, Computers, Groups, Disabled) with IT, Sales, and Finance departments
- Created users and security groups following the AGDLP model (Accounts → Global groups → Domain Local groups → Permissions)
- Configured an SMB file share with NTFS permissions limited to the Finance group
- Joined a Windows 11 client to the domain and tested access as users from different departments
- Wrote Group Policy objects for password and lockout policy, automatic drive mapping, and Control Panel restrictions
- Automated user onboarding and offboarding with PowerShell

## OU Structure

```
lab.local
└── LabCorp
    ├── Computers
    │   └── Workstations
    ├── Disabled
    ├── Groups
    └── Users
        ├── Finance
        ├── IT
        └── Sales
```

Users are separated by department so Group Policy can be linked at the right level. Computers have their own OU so workstation policies stay separate from user policies. Offboarded accounts go to the Disabled OU rather than being deleted.

## Walkthrough

### 1. Users, Groups, and Domain Join

Created sample users in each department OU and added each to a matching global security group (`GG-IT`, `GG-Sales`, `GG-Finance`). Then joined CLIENT01 to the domain after pointing its DNS at the domain controller.

![Groups and users](Screenshots/03-groups-and-users.png)
![Domain join](Screenshots/04-domain-join.png)

### 2. File Share and Permissions (AGDLP)

Users go into global groups (`GG-Finance`), which go into a domain local group (`DL-Finance-Modify`), which is the only group granted NTFS permissions on `C:\Shares\Finance`. Inheritance is removed and only SYSTEM, Domain Admins, and the Finance group have access. Share permissions are left open and NTFS does the restricting, which is standard practice. Managing access then means changing group membership, not editing folder permissions.

![Share permissions](Screenshots/05-share-permissions.png)

### 3. Group Policy

| GPO | Linked to | Purpose |
|---|---|---|
| Default Domain Policy | Domain | 10-character minimum, complexity enabled, 90-day max age, lockout after 5 failed attempts (15-minute duration and reset) |
| Drive Map - Finance | LabCorp OU | Maps `F:` to `\\DC01\Finance`, using item-level targeting so only `GG-Finance` members receive it |
| Restrict Control Panel - Sales | Sales OU | Blocks access to Control Panel and PC settings |

![Password policy GPO](Screenshots/06-gpo-password-policy.png)
![Drive map GPO](Screenshots/07-gpo-drive-map.png)

### 4. Testing and Verification

| User | Department | Test | Result |
|---|---|---|---|
| jsmith | Finance | Log in and open File Explorer | `F:` drive mapped automatically, `budget.txt` opens |
| mjohnson | Sales | Open `\\DC01\Finance` | Access Denied |
| mjohnson | Sales | Open Control Panel | Blocked by policy |

I also ran `gpresult /r /scope user` as jsmith to confirm which GPOs applied and which groups the user was in.

![Finance drive mapped](Screenshots/08-finance-drive-mapped.png)
![Budget file opened from mapped drive](Screenshots/08-budget.txt.png)
![Access denied for Sales user](Screenshots/09-access-denied.png)
![Control Panel blocked](Screenshots/10-control-panel-blocked.png)
![gpresult output](Screenshots/11-gpresult.png)

### 5. PowerShell Automation

Two scripts handle the user lifecycle:

- [`scripts/Onboard-User.ps1`](scripts/Onboard-User.ps1) creates the user in the correct department OU, sets a temporary password that must be changed at first login, and adds the user to their department group. It checks for an existing account first so it never creates duplicates.
- [`scripts/Offboard-User.ps1`](scripts/Offboard-User.ps1) disables the account, removes all group memberships, stamps the description with the date, and moves the account to the Disabled OU.

Offboarding disables and archives accounts instead of deleting them, which matches common retention practice: the account is available if the person returns or someone needs their data. I confirmed the safeguard works: trying to onboard a user whose account was only disabled correctly produced an "already exists" warning.

![Onboard script](Screenshots/12-onboard-script.png)
![Offboard script](Screenshots/13-offboard-script.png)

### 6. Helpdesk Scenarios

I broke things on purpose and fixed them the way a helpdesk technician would.

**Locked-out account**
- **Symptom:** jsmith could not log in on CLIENT01 after five failed password attempts.
- **Diagnosis:** The Default Domain Policy locks accounts after 5 bad attempts. Confirmed with `Get-ADUser jsmith -Properties LockedOut | Select Name, LockedOut`, which returned `True`.
- **Fix:** `Unlock-ADAccount -Identity jsmith`, then verified `LockedOut` returned `False` and the user could log in.

**Password reset**
- **Symptom:** User forgot their password.
- **Fix:** `Set-ADAccountPassword -Identity jsmith -Reset -NewPassword (Read-Host -AsSecureString "New temp password")` followed by `Set-ADUser jsmith -ChangePasswordAtLogon $true`, so the user must choose a new password at next login.

**DNS misconfiguration (domain login failing)**
- **Symptom:** After changing CLIENT01's DNS server to 8.8.8.8, domain lookups failed.
- **Diagnosis:** `nslookup lab.local` and `nltest /dsgetdc:lab.local` both failed. `ipconfig /all` showed the DNS server as 8.8.8.8 instead of the domain controller (192.168.10.10). Domain-joined machines need DNS pointed at the DC to locate it.
- **Fix:** `Set-DnsClientServerAddress -InterfaceAlias "Ethernet" -ServerAddresses 192.168.10.10`, then both commands succeeded.

## Troubleshooting Log

Real problems I hit while building this:

- **Domain join failed ("domain either does not exist or could not be contacted"):** `nslookup lab.local` was timing out. The cause was a failed `New-NetIPAddress` command (Windows System Error 87), so CLIENT01 never received its static IP and couldn't reach the DC, even though its DNS server setting was correct. I cleared the adapter's DHCP and IP configuration, set the static IP again, and verified with `Test-Connection 192.168.10.10` and `nslookup lab.local` before retrying the join.
- **Pasted PowerShell commands merged together:** Pasting a multi-line block into the VM's PowerShell window caused two commands to run together and fail with a parameter error. I switched to running commands one at a time.
- **Re-adding an offboarded user failed:** Expected behavior, since offboarding keeps the account in the Disabled OU. I either re-enable the account and move it back (returning employee) or delete it for a clean test.

## Skills Demonstrated

Active Directory, DNS, Group Policy, NTFS and SMB permissions, AGDLP, PowerShell scripting, Windows Server administration, Windows 11 administration, virtualization (VirtualBox), user lifecycle management, network troubleshooting

## Possible Next Steps

- Add a second GPO linked to the workstations OU
- Extend the onboarding script to re-enable disabled accounts instead of just warning
- Add a helpdesk ticketing system (osTicket or GLPI) and resolve realistic tickets against this environment
