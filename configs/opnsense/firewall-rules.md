# OPNsense rule set

## Aliases

| Name | Type | Content | Purpose |
|---|---|---|---|
| `ADMIN_HOSTS` | Host(s) | admin PC IP, Proxmox host IP | Only hosts allowed to manage the lab from the home side |
| `HOME_NET` | Network(s) | 192.168.4.0/24 | Destination the lab must never reach |
| `WAZUH_DASH` | Port(s) | 8443 | External port for the Wazuh dashboard forward |

The Proxmox host is in `ADMIN_HOSTS` because browser traffic arriving through a remote-access connector on the host is sourced from the host's IP (see [troubleshooting](../../docs/troubleshooting.md#gui-traffic-arrived-from-the-wrong-source-ip)).

## WAN

| Action | Proto | Source | Destination | Port | Description |
|---|---|---|---|---|---|
| Pass | TCP | ADMIN_HOSTS | This Firewall | 443 | GUI from admin hosts |
| Pass (via NAT) | TCP | ADMIN_HOSTS | 10.10.10.20 | 443 | Wazuh dashboard (created by the port forward) |

**Destination NAT:** WAN, TCP, source `ADMIN_HOSTS`, destination WAN address port `WAZUH_DASH` → `10.10.10.20:443`, firewall rule = **Pass**.

## LAN (VLAN 10)

| # | Action | Source | Destination | Log | Description |
|---|---|---|---|---|---|
| 1 | **Block** | LAN net | HOME_NET | ✓ | Lab cannot reach home |
| 2 | Pass | LAN net | any | | Default allow LAN to any |

## ATTACK (VLAN 20)

| # | Action | Proto | Source | Destination | Port | Log | Description |
|---|---|---|---|---|---|---|---|
| 1 | Pass | TCP/UDP | ATTACK net | This Firewall | 53 | | Allow DNS |
| 2 | **Block** | any | ATTACK net | This Firewall | any | ✓ | No firewall access from Kali |
| 3 | **Block** | any | ATTACK net | HOME_NET | any | ✓ | Attacker cannot reach home |
| 4 | Pass | any | ATTACK net | any | any | | Attacker to lab + internet |

## Gotchas

- Source and destination selectors are **multi-select**. Picking an alias while *Single host or Network* is still ticked produces "A value is required".
- A rule created with **no interface** selected becomes a floating rule (`*` interface), evaluated before all interface rules.
- To reorder, tick exactly **one** rule's selection box (far-left column, not the Enabled tick), then click ← on the rule it should precede.
