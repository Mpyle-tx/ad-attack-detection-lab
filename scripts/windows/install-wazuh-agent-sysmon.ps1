# Install the Wazuh agent + Sysmon and ship Sysmon logs to the manager.
# Run from an elevated session of an ADMINISTRATOR account (not a standard user who
# was elevated per-command). A silent MSI as a standard user fails with error 1603.
#
#   .\install-wazuh-agent-sysmon.ps1 -Manager 10.10.10.20 -Version 4.14.9-1

param(
    [string]$Manager = "10.10.10.20",
    [string]$Version = "4.14.9-1"   # must match the manager version or be older
)
$ErrorActionPreference = 'Stop'

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { throw "Run this from an elevated administrator session." }

# 1. Wazuh agent
$msi = "C:\wazuh-agent.msi"
Invoke-WebRequest -Uri "https://packages.wazuh.com/4.x/windows/wazuh-agent-$Version.msi" -OutFile $msi
Start-Process msiexec.exe -Wait -ArgumentList "/i $msi /q WAZUH_MANAGER=$Manager /l*v C:\wazuh-install.log"
if (-not (Get-Service WazuhSvc -ErrorAction SilentlyContinue)) {
    Get-Content C:\wazuh-install.log -Tail 30
    throw "Wazuh agent install failed. See C:\wazuh-install.log"
}
Start-Service WazuhSvc

# 2. Sysmon with the SwiftOnSecurity baseline
New-Item -ItemType Directory C:\Sysmon -Force | Out-Null
Invoke-WebRequest https://download.sysinternals.com/files/Sysmon.zip -OutFile C:\Sysmon\Sysmon.zip
Expand-Archive C:\Sysmon\Sysmon.zip C:\Sysmon -Force
Invoke-WebRequest https://github.com/SwiftOnSecurity/sysmon-config/raw/master/sysmonconfig-export.xml `
    -OutFile C:\Sysmon\sysmonconfig.xml
if (Get-Service Sysmon64 -ErrorAction SilentlyContinue) {
    C:\Sysmon\Sysmon64.exe -c C:\Sysmon\sysmonconfig.xml      # already installed: update config
} else {
    C:\Sysmon\Sysmon64.exe -accepteula -i C:\Sysmon\sysmonconfig.xml
}

# 3. Ship the Sysmon channel, once
$conf = "C:\Program Files (x86)\ossec-agent\ossec.conf"
if (-not (Select-String -Path $conf -Pattern "Sysmon/Operational" -Quiet)) {
    Add-Content $conf "`n<ossec_config>`n  <localfile>`n    <location>Microsoft-Windows-Sysmon/Operational</location>`n    <log_format>eventchannel</log_format>`n  </localfile>`n</ossec_config>"
}
Restart-Service WazuhSvc

Get-Service WazuhSvc, Sysmon64 | Select-Object Name, Status
"Sysmon blocks in ossec.conf: " + (Select-String -Path $conf -Pattern "Sysmon/Operational").Count
