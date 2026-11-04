# Promote DC01 to the first DC of a new forest.
# Run elevated on a server already renamed to DC01 with a static IP.

$ErrorActionPreference = 'Stop'

if ($env:COMPUTERNAME -ne 'DC01') {
    throw "Rename this server to DC01 first: Rename-Computer DC01 -Restart"
}

Install-WindowsFeature AD-Domain-Services -IncludeManagementTools

Install-ADDSForest `
    -DomainName "corp.internal" `
    -DomainNetbiosName "CORP" `
    -InstallDns `
    -SafeModeAdministratorPassword (Read-Host -AsSecureString "DSRM password") `
    -Force

# The server reboots automatically. Afterwards, log in as CORP\Administrator and check:
#   Get-ADDomain | Select DNSRoot, NetBIOSName
#   Get-DnsServerForwarder
