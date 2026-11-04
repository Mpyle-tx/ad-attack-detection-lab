# 02 · Active Directory: DC01 and WS01

## DC01: Windows Server 2022

1. Install **Standard Evaluation (Desktop Experience)**. At the disk screen, choose *Load driver* → virtio CD → `vioscsi\2k22\amd64`.
2. Run `virtio-win-guest-tools.exe` from the virtio CD (NIC driver + QEMU guest agent).
3. Static IP `10.10.10.10/24`, gateway `10.10.10.1`, DNS `10.10.10.1`. Rename to `DC01` **before** promotion.
4. Promote: [`scripts/ad/01-promote-dc.ps1`](../scripts/ad/01-promote-dc.ps1). Domain `corp.internal` (`.internal` is reserved for private use and avoids `.local`/mDNS conflicts).
5. Seed users and the vulnerable service account: [`scripts/ad/02-seed-lab.ps1`](../scripts/ad/02-seed-lab.ps1).
6. Enable auditing: [`scripts/ad/03-audit-policy.ps1`](../scripts/ad/03-audit-policy.ps1).

Verify:

```powershell
Get-ADDomain | Select DNSRoot, NetBIOSName
Get-DnsServerForwarder                 # 10.10.10.1
auditpol /get /category:"Account Logon" # Success and Failure
```

### Seeded objects

| Object | OU | Password | Purpose |
|---|---|---|---|
| jsmith, mjones, bwilson, alee | Lab Users | `Summer2026!` | Ordinary domain users, the initial foothold |
| **svc_sql** | Service Accounts | `Password1`, never expires | SPN `MSSQLSvc/sql01.corp.internal:1433`, member of **Domain Admins**, deliberately Kerberoastable |

## WS01: Windows 11 Enterprise

VM uses OVMF (UEFI), Secure Boot keys, and a v2.0 TPM state disk. The UEFI "press any key" window is about 2 seconds.

1. Disk driver: `vioscsi\w11\amd64`. During OOBE, choose *Domain join instead* and create a local `labadmin`.
2. Install virtio guest tools.
3. DNS must point at the DC. Either set the LAN DHCP options in OPNsense (`dns-server [6] = 10.10.10.10`, `domain-name [15] = corp.internal`), or set it manually from an elevated shell:

   ```powershell
   Set-DnsClientServerAddress -InterfaceAlias Ethernet -ServerAddresses 10.10.10.10
   Resolve-DnsName corp.internal          # → 10.10.10.10
   ```

4. Join and rename **as two steps**. Combining them can join successfully but fail the rename (`FailToRenameAfterJoinDomain`):

   ```powershell
   Add-Computer -DomainName corp.internal -Credential CORP\Administrator -Restart
   # after reboot, elevated:
   Rename-Computer -NewName WS01 -DomainCredential CORP\Administrator -Restart
   ```

5. Log in as `CORP\jsmith` for day-to-day use. Do installs from an elevated `CORP\Administrator` session (see [troubleshooting](troubleshooting.md#msi-1603-when-installing-as-a-standard-user)).

Verify:

```powershell
whoami                              # corp\jsmith
nltest /dsgetdc:corp.internal       # DC01, PDC GC KDC DNS
```

```powershell
# on DC01: no stale computer objects
Get-ADComputer -Filter * | Select Name   # DC01, WS01
```
