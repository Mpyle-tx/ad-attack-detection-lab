# 01 · Network: Proxmox, switch, OPNsense

Goal: two isolated lab subnets that can reach the internet through OPNsense but can never reach the home network, plus a SPAN port for passive capture.

## IP and VLAN plan

| Network | VLAN | Subnet | Gateway | DHCP |
|---|---|---|---|---|
| Home | 1 (untagged) | 192.168.4.0/24 | home router | home router |
| LAB | 10 | 10.10.10.0/24 | 10.10.10.1 | .41–.245 (statics below .41) |
| ATTACK | 20 | 10.10.20.0/24 | 10.10.20.1 | .100–.199 |
| SPAN | none | — | — | — |

## 1. Proxmox host networking

Make `vmbr0` VLAN-aware and add a capture bridge on the spare NIC. Full file: [`configs/proxmox/interfaces.example`](../configs/proxmox/interfaces.example).

Do this from the iDRAC/IPMI console, not SSH, and back up first:

```bash
cp /etc/network/interfaces /etc/network/interfaces.bak-$(date +%F)
# edit, then:
ifreload -a
bridge -c vlan show dev eno1     # expect: 1 PVID Egress Untagged, 2-4094
ip -br link show eno2            # expect: PROMISC
ping -c3 <home-gateway>
```

Rollback if networking breaks:

```bash
cp /etc/network/interfaces.bak-$(date +%F) /etc/network/interfaces && ifreload -a
```

## 2. Managed switch (SODOLA SL902)

First identify which SFP+ port is the server and which is the uplink. Compare `ip neigh` (gateway MAC) and `/sys/class/net/eno1/address` against the switch's MAC table. Proxmox VM MACs (`BC:24:11:…`) all land on the server port.

| Port | Connected to | Mode | Native/Access | Allowed |
|---|---|---|---|---|
| 1 | R630 eno2 | Mirror destination | — | — |
| 2 | Physical lab port | Access | 10 | — |
| 3 | spare | Trunk (default) | 1 | 1 |
| 4 | iDRAC | Trunk (default) | 1 | 1 |
| 5 | R630 eno1 | **Trunk** | **1** | **1, 10, 20** |
| 6 | Fiber uplink | Trunk (default) | 1 | 1 |

Order matters:
1. **VLAN Setting:** create VLAN 10 `Lab` and VLAN 20 `ATTACK`.
2. **Port VLAN:** set port 2 to Access 10, and port 5 to Trunk with native 1, allowed 1/10/20.
3. **VLAN Setting:** enable 802.1Q enforcement last. Disabling it is the instant rollback.
4. **Port Mirror:** Group 1, source port 6, direction Both, destination port 1.
5. **Save the configuration**, or it is lost on reboot.

The switch web UI allows one session at a time. A second browser tab shows a blank or timeout page.

Verify the mirror (traffic not addressed to the host proves it works):

```bash
timeout 15 tcpdump -i eno2 -nn -c 30 not host <proxmox-ip>
```

## 3. OPNsense VM

Created by [`scripts/proxmox/create-lab-vms.sh`](../scripts/proxmox/create-lab-vms.sh). Three NICs on `vmbr0`: untagged (WAN), `tag=10` (LAN), and `tag=20` (OPT1, renamed ATTACK). Give it **4 GB RAM**. The installer warns below 3 GB, and Suricata needs headroom later.

Console assignment: **WAN = vtnet0, LAN = vtnet1, OPT1 = vtnet2**. Auto-detect put LAN on vtnet0 (the home network) with a DHCP server running, so assign the interfaces manually.

Key settings:
- **Interfaces → WAN:** uncheck *Block private networks* and *Block bogon networks*. The WAN *is* an RFC1918 network.
- **Firewall → Settings → Advanced:** enable *Disable reply-to*. Admin traffic comes from the same subnet as the WAN gateway (see [troubleshooting](troubleshooting.md#reply-to-breaks-same-subnet-wan-access)).
- **Services → Dnsmasq → General → Interface:** include both LAN and ATTACK.
- Reserve the WAN address on the home router so the port forward stays valid.

Firewall rules: [`configs/opnsense/firewall-rules.md`](../configs/opnsense/firewall-rules.md).

## Verification

From DC01 (LAB) and Kali (ATTACK):

| Test | Expected |
|---|---|
| `ping 10.10.10.1` / `10.10.20.1` | ✅ |
| `ping 1.1.1.1` | ✅ (NAT out) |
| `ping <home gateway>` | ❌ blocked, visible in Firewall → Log Files → Live View |
| Kali → `ping 10.10.10.10` | ✅ TTL 127 (one routed hop) |
