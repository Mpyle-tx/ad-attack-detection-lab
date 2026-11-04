# Enable the auditing that makes AD attacks visible. Run elevated on DC01.
# For multiple machines, push the same settings via GPO (Advanced Audit Policy Configuration).

$ErrorActionPreference = 'Stop'

$subcategories = @{
    "Credential Validation"              = "/success:enable /failure:enable"
    "Kerberos Authentication Service"    = "/success:enable /failure:enable"
    "Kerberos Service Ticket Operations" = "/success:enable /failure:enable"
    "Logon"                              = "/success:enable /failure:enable"
    "Process Creation"                   = "/success:enable"
    "Directory Service Access"           = "/success:enable"
    "Directory Service Changes"          = "/success:enable"
}
foreach ($s in $subcategories.GetEnumerator()) {
    $apArgs = @("/set", "/subcategory:$($s.Key)") + $s.Value.Split(' ')
    & auditpol.exe @apArgs | Out-Null
}

# Stop legacy (basic) audit policy from overriding advanced subcategories
reg add HKLM\System\CurrentControlSet\Control\Lsa /v SCENoApplyLegacyAuditPolicy /t REG_DWORD /d 1 /f | Out-Null

# Include full command lines in event 4688
reg add HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System\Audit `
    /v ProcessCreationIncludeCmdLine_Enabled /t REG_DWORD /d 1 /f | Out-Null

auditpol /get /category:"Account Logon"
auditpol /get /subcategory:"Process Creation"
