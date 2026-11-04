# Evidence

Screenshots referenced by the docs and exercises. Redact anything real (public hostnames, personal accounts, non-lab passwords) before committing.

| File | Shows | Status |
|---|---|---|
| `00-kali-isolation.png` | Kali on 10.10.20.118 reaches DC01 (TTL 127) but the home gateway is blocked | ✅ |
| `00-agents-active.png` | Wazuh Endpoints: DC01 (001) and WS01 (002) active, v4.14.9 | ✅ |
| `01-kerberoast-pwn3d.png` | hashcat `:Password1` and NetExec `(Pwn3d!)` on DC01 | ✅ |
| `01-kerberoast-wazuh-alert.png` | Wazuh alert for rule 100100 tagged T1558.003 | ⏳ capture after deploying the rule |