# 04 · Attacker: Kali on the ATTACK VLAN

VM 404, `tag=20`. It gets a 10.10.20.x lease from OPNsense and can reach the lab and the internet, but not the home network or the firewall itself.

1. Text installer: DHCP networking, no domain, guided whole-disk partitioning, default software (Xfce + top10 + default tools), GRUB to `/dev/sda`.
2. If DHCP fails during install, confirm Dnsmasq listens on **ATTACK** (Services → Dnsmasq → General → Interface), apply, then choose *Retry network autoconfiguration*.
3. Use the Xfce desktop terminal. The raw tty in the noVNC console can drop keystrokes.

   ```bash
   sudo systemctl enable --now lightdm
   ```

4. Tools and wordlist:

   ```bash
   sudo apt update
   sudo apt -y install qemu-guest-agent netexec
   sudo systemctl enable --now qemu-guest-agent
   sudo gunzip /usr/share/wordlists/rockyou.txt.gz
   ```

5. Snapshot: `qm snapshot 404 clean-base`.

## Isolation check

```bash
ip -br a                 # 10.10.20.x
ping -c2 10.10.10.10     # replies, TTL 127
ping -c2 192.168.4.1     # 100% loss: blocked and logged by "Attacker cannot reach home"
nxc smb 10.10.10.10 -u jsmith -p 'Summer2026!' -d corp.internal   # [+] valid domain creds
```

![Isolation check](../evidence/00-kali-isolation.png)

## Operating rules

- Kali never holds real credentials or personal sessions. Treat the whole lab as compromised by design.
- Before each exercise, roll back to `monitored-base`. Afterwards, write it up in `exercises/` with evidence screenshots.
