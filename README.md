# AD Attack & Detection Lab

A self-hosted purple-team range on a single Proxmox server: an isolated Active Directory domain, a Wazuh SIEM fed by Sysmon and Windows audit logs, and a Kali attacker on its own VLAN. Every exercise follows the same loop: **attack → hunt → detect → harden → roll back**.

> Built and documented by Michael Pyle. Everything here runs on a Dell PowerEdge R630 homelab and is fully isolated from the home network.

---

## Architecture

```mermaid
flowchart LR
    subgraph HOME["Home LAN 192.168.4.0/24 (VLAN 1)"]
        admin["Admin PC"]
        pve["Proxmox host<br/>R630"]
    end

    subgraph SW["Managed switch (SODOLA)"]
        trunk["Port 5: trunk 1,10,20"]
        mirror["Port 6 → Port 1<br/>SPAN mirror"]
    end

    opn{{"OPNsense<br/>WAN 192.168.4.216"}}

    subgraph LAB["LAB VLAN 10 · 10.10.10.0/24"]
        dc["DC01<br/>10.10.10.10<br/>Server 2022 · AD DS · DNS"]
        ws["WS01<br/>DHCP · Win 11 Ent"]
        wz["Wazuh<br/>10.10.10.20<br/>SIEM"]
    end

    subgraph ATK["ATTACK VLAN 20 · 10.10.20.0/24"]
        kali["Kali<br/>DHCP"]
    end

    admin -- "HTTPS 443 / 8443 only<br/>(ADMIN_HOSTS)" --> opn
    opn --- LAB
    opn --- ATK
    kali -- "allowed" --> LAB
    LAB -. "blocked + logged" .-> HOME
    ATK -. "blocked + logged" .-> HOME
    dc -- "agent + Sysmon" --> wz
    ws -- "agent + Sysmon" --> wz
    mirror -. "eno2 capture bridge" .-> pve
```

| Component | VMID | Role | Address |
|---|---|---|---|
| OPNsense 26.7 | 400 | Router/firewall for both lab VLANs, DHCP (Dnsmasq), DNS (Unbound) | WAN DHCP-reserved · LAN 10.10.10.1 · ATTACK 10.10.20.1 |
| DC01 | 401 | Windows Server 2022, AD DS + DNS for `corp.internal` | 10.10.10.10 (static) |
| WS01 | 402 | Windows 11 Enterprise, domain-joined workstation | DHCP (10.10.10.41–245) |
| Wazuh 4.14 | 403 | All-in-one indexer, manager, dashboard on Ubuntu 24.04 | 10.10.10.20 (static) |
| Kali | 404 | Attacker, ATTACK VLAN only | DHCP (10.10.20.100–199) |

## Design decisions

- **Isolation first.** Lab and attack subnets sit behind OPNsense. The first rule on each lab interface blocks the home network, and every block is logged. The only inbound paths are the OPNsense GUI and a port forward to the Wazuh dashboard, both limited to an `ADMIN_HOSTS` alias.
- **VLANs, not dedicated NICs.** The Proxmox bridge is VLAN-aware, so lab VMs are just tagged NICs. A managed switch port can drop a physical laptop onto VLAN 10 when needed.
- **Real network telemetry.** A switch SPAN port mirrors the uplink to a dedicated, promiscuous NIC (`vmbr3`) for future Zeek/Suricata sensors.
- **Logging before attacking.** Advanced Audit Policy (Success *and* Failure), command-line process auditing, and Sysmon are in place before the first attack, so there is evidence to hunt.
- **Disposable by design.** Every VM has `clean-base` / `monitored-base` snapshots. A `lab` script starts the range in dependency order and shuts it down cleanly.

## Repository layout

```
docs/          Build guides, in order (network → AD → SIEM → attacker) + troubleshooting
exercises/     Attack/detect write-ups, one per technique
configs/       Proxmox network, OPNsense rules, Wazuh rules and agent config
scripts/       Proxmox VM creation + lab start/stop, AD seeding, audit policy, agent install
evidence/      Screenshots referenced by the exercises
```

## Exercises

| # | Technique | MITRE ATT&CK | Detection | Status |
|---|---|---|---|---|
| 01 | [Kerberoasting](exercises/01-kerberoasting.md) | T1558.003 | Custom Wazuh rule 100100 (RC4 TGS, event 4769) | ✅ Attack done · detection in progress |
| 02 | Password spraying | T1110.003 | 4625 / 4771 burst correlation | Planned |
| 03 | AS-REP roasting | T1558.004 | 4768 with pre-auth disabled | Planned |
| 04 | BloodHound / AD enumeration | T1087.002 | LDAP query volume, Sysmon network events | Planned |
| 05 | Pass-the-hash / lateral movement | T1550.002 | 4624 logon type 3 + NTLM from non-admin hosts | Planned |

## Quick start

```bash
# On the Proxmox host
lab start     # OPNsense → DC01 → Wazuh → WS01 → Kali, with pauses for DHCP/DNS/AD
lab status
lab stop      # reverse order, clean guest-agent shutdowns
```

Full build steps are in [`docs/`](docs/), starting with [01-network.md](docs/01-network.md).

## Skills demonstrated

Proxmox virtualization and storage (LVM-thin, snapshots) · 802.1Q VLANs, trunking and port mirroring · OPNsense firewall policy, aliases, NAT · Active Directory deployment and Group Policy auditing · Wazuh SIEM deployment and custom rule writing · Sysmon · Kerberos internals · offensive tooling (Impacket, NetExec, hashcat) · structured troubleshooting with packet captures (see [troubleshooting.md](docs/troubleshooting.md)).

---

**⚠ Lab-only credentials.** The passwords in this repo (`Summer2026!`, `Password1`) are deliberately weak so the attacks work. They exist only inside an isolated lab. Never reuse this configuration anywhere real.
