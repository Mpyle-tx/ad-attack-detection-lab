# Seed corp.internal with lab users and a deliberately vulnerable service account.
# LAB USE ONLY: these credentials are intentionally weak.

$ErrorActionPreference = 'Stop'
$base = "DC=corp,DC=internal"

foreach ($ou in "Lab Users", "Service Accounts") {
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$ou'" -ErrorAction SilentlyContinue)) {
        New-ADOrganizationalUnit -Name $ou -Path $base
    }
}

$userPw = ConvertTo-SecureString "Summer2026!" -AsPlainText -Force
foreach ($u in "jsmith", "mjones", "bwilson", "alee") {
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$u'" -ErrorAction SilentlyContinue)) {
        New-ADUser -Name $u -SamAccountName $u -UserPrincipalName "$u@corp.internal" `
            -Path "OU=Lab Users,$base" -AccountPassword $userPw -Enabled $true
    }
}

# Kerberoasting target: SPN + weak password + Domain Admins (MITRE T1558.003)
$svcPw = ConvertTo-SecureString "Password1" -AsPlainText -Force
if (-not (Get-ADUser -Filter "SamAccountName -eq 'svc_sql'" -ErrorAction SilentlyContinue)) {
    New-ADUser -Name "svc_sql" -SamAccountName "svc_sql" -Path "OU=Service Accounts,$base" `
        -AccountPassword $svcPw -Enabled $true -PasswordNeverExpires $true
}
Set-ADUser svc_sql -ServicePrincipalNames @{Add = "MSSQLSvc/sql01.corp.internal:1433"}
Add-ADGroupMember "Domain Admins" svc_sql

Get-ADUser -Filter * -SearchBase "OU=Lab Users,$base" | Select-Object Name
Get-ADUser svc_sql -Properties ServicePrincipalName, MemberOf |
    Select-Object ServicePrincipalName, MemberOf
