# 03 · SIEM: Wazuh + Sysmon

## Wazuh server (Ubuntu 24.04, 4 vCPU / 8 GB / 100 GB)

1. During the Ubuntu install, set a static IP `10.10.10.20/24`, gateway `10.10.10.1`, DNS `10.10.10.10`, search domain `corp.internal`. **Expand `ubuntu-lv`** to the full disk. The default only uses about half, and the indexer grows over time.
2. Install the guest agent and update:

   ```bash
   sudo apt update && sudo apt -y full-upgrade
   sudo apt -y install qemu-guest-agent && sudo systemctl enable --now qemu-guest-agent
   ```

3. All-in-one install (indexer + manager + dashboard):

   ```bash
   curl -sSL -o wazuh-install.sh https://packages.wazuh.com/4.14/wazuh-install.sh
   sudo bash ./wazuh-install.sh -a
   ```

   Use `-o <file>`, not `-sO`: a lowercase `o` prints the script to the terminal instead of saving it.

4. Pin the version (recommended by Wazuh) so an `apt upgrade` can't break the stack:

   ```bash
   sudo sed -i "s/^deb /#deb /" /etc/apt/sources.list.d/wazuh.list && sudo apt update
   ```

5. Credentials are printed at the end of the install and stored in `wazuh-install-files.tar`. Store them in a password manager. Never commit them.

The dashboard is reached through the OPNsense port forward (`https://<opnsense-wan>:8443`), limited to `ADMIN_HOSTS`.

## Agents + Sysmon (DC01 and WS01)

Run [`scripts/windows/install-wazuh-agent-sysmon.ps1`](../scripts/windows/install-wazuh-agent-sysmon.ps1) from an **elevated session of an actual administrator account**. It:

1. Installs the Wazuh agent (same version as the manager or older) pointed at `10.10.10.20`.
2. Installs Sysmon with the [SwiftOnSecurity](https://github.com/SwiftOnSecurity/sysmon-config) baseline config.
3. Adds the Sysmon Operational channel to `ossec.conf` **only if it isn't already there**. A duplicate block makes the agent read, and alert on, every Sysmon event twice.

Agent config snippet: [`configs/wazuh/ossec-sysmon-localfile.xml`](../configs/wazuh/ossec-sysmon-localfile.xml).

## Verify

- Dashboard → **Endpoints**: DC01 (001) and WS01 (002) both `active`.
- Threat Hunting: `agent.name:DC01 and rule.groups:sysmon` returns Sysmon events (event ID 1, process creation).

![Agents active](../evidence/00-agents-active.png)

## Custom rules

[`configs/wazuh/local_rules.xml`](../configs/wazuh/local_rules.xml) → `/var/ossec/etc/rules/local_rules.xml` on the manager:

```bash
sudo /var/ossec/bin/wazuh-analysisd -t && sudo systemctl restart wazuh-manager
```

### Why custom rules are needed

Wazuh indexes **alerts**, not every log line. A successful Kerberos service-ticket request (4769) matches no default alert, so a completed Kerberoast leaves nothing searchable in the dashboard until a rule promotes it. A failed logon (4625), by contrast, alerts out of the box.
