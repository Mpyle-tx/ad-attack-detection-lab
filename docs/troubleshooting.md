# Troubleshooting log

Real problems hit during the build, how each was diagnosed, and the fix. The diagnosis method is the point: each one was narrowed down with evidence (captures, logs, MAC tables) rather than guesswork.

---

### Reply-to breaks same-subnet WAN access
**Symptom:** The OPNsense GUI timed out from the admin PC even with a correct WAN pass rule loaded.
**Diagnosis:** `pfctl -sr` showed the rule carried `reply-to (vtnet0 192.168.4.1)`. OPNsense adds reply-to on WAN rules, forcing replies through the WAN gateway instead of straight back to a client on the same subnet. The result is asymmetric routing and dropped sessions.
**Fix:** Firewall → Settings → Advanced → *Disable reply-to*.

### GUI traffic arrived from the wrong source IP
**Symptom:** Still timing out after the reply-to fix, with the pass rule matching `192.168.4.249` (admin PC).
**Diagnosis:** `tcpdump -eni vtnet0 tcp port 443` showed SYNs from **192.168.4.103 (the Proxmox host)** with **MSS 1240**. The reduced MSS pointed to a tunnel: browser traffic was going through a remote-access connector running on the host, so it reached OPNsense with the host's address. Retransmitted SYNs with identical sequence numbers confirmed pf was dropping them.
**Fix:** An `ADMIN_HOSTS` alias containing both IPs, used as the rule source.

### pf kept re-enabling itself
**Symptom:** `pfctl -d` worked for a few seconds, then the GUI dropped again.
**Diagnosis:** Filter reloads (DHCP/DHCPv6 renewals on WAN) re-enable pf.
**Fix (temporary access only):** `sh -c 'while true; do pfctl -d; sleep 2; done'` while fixing rules, then Ctrl+C and `pfctl -e`. The OPNsense root shell is csh, so bash loop syntax fails without `sh -c`.

### Installer put LAN on the home network
**Symptom:** OPNsense auto-assigned LAN = vtnet0 (untagged home network) with its DHCP server running. That's a rogue DHCP risk for the whole house.
**Fix:** Disconnect the NIC in Proxmox immediately, reassign interfaces manually (WAN vtnet0 / LAN vtnet1 / OPT1 vtnet2), then reconnect.

### Port forward never matched
**Symptom:** Wazuh dashboard on :8443 timed out. `pfctl -s nat | grep 8443` was empty and the Wazuh tcpdump saw nothing.
**Diagnosis:** The new Destination NAT editor only offers named ports, so the rule had been saved as "any" or not at all. The *Firewall rule* field was also set to *Manual*, which translates traffic without permitting it.
**Fix:** A Port(s) alias `WAZUH_DASH = 8443`, and firewall rule association = **Pass**. Reload the page after creating the alias, because open editors cache the alias list.

### MSI 1603 when installing as a standard user
**Symptom:** The Wazuh agent MSI "ran" but no `WazuhSvc` existed.
**Diagnosis:** The verbose MSI log ended in error 1603, and `whoami` returned `corp\jsmith`. Silent (`/q`) installs suppress the UAC prompt, so the install ran without rights to Program Files or the service manager.
**Fix:** Install from a session logged in as `CORP\Administrator`. Always run `msiexec` via `Start-Process -Wait … /l*v <log>` so failures leave evidence.

### Domain join succeeded but rename failed
**Symptom:** `Add-Computer -NewName WS01` returned `FailToRenameAfterJoinDomain`, and retries said "already in that domain".
**Fix:** Join first, then `Rename-Computer -DomainCredential` as a separate step. Confirm no stale computer object with `Get-ADComputer`.

### Duplicate Sysmon ingestion
**Symptom:** The `Add-Content` for the Sysmon localfile block was accidentally run twice on DC01.
**Fix:** Check with `(Select-String ossec.conf -Pattern "Sysmon/Operational").Count`, which must be 1. The install script now checks before appending.

### Wazuh never shows a successful Kerberoast
**Symptom:** A 4769 search returned nothing after a successful attack.
**Cause:** No default rule matches the event, so Wazuh never indexes it as an alert.
**Fix:** Custom rule 100100 (see [exercise 01](../exercises/01-kerberoasting.md)).

### Shutdowns hang for 3 minutes per Windows VM
**Symptom:** `lab stop` printed `QEMU Guest Agent is not running` for DC01/WS01. DC01 was eventually SIGTERM'd.
**Fix:** Install `qemu-ga-x86_64.msi` from the virtio ISO and set the service to Automatic. Verify with `qm agent <id> ping`.

### Small stuff
- **iDRAC8 SSH:** "Corrupted MAC on input" from modern OpenSSH. Use `ssh -m hmac-sha2-256 root@<idrac>`.
- **`curl -sO` vs `-so`:** a lowercase `o` printed the installer to stdout. Use `-o <file>` explicitly.
- **Sysmon-modular config 404:** the raw URL had moved. The SwiftOnSecurity baseline was used instead.
- **Paste truncation in noVNC:** long commands got cut off (`-o` with no filename). Paste in short pieces, or work from the guest's desktop terminal.
- **Thin-pool overcommit warnings:** expected with thin provisioning. Watch real usage with `lvs -o lv_name,data_percent <vg>/<pool>` and act around 85%.
