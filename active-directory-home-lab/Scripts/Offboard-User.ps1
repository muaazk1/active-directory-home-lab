param([Parameter(Mandatory)][string]$Sam)

$user = Get-ADUser $Sam -Properties MemberOf
Disable-ADAccount -Identity $Sam
foreach ($g in $user.MemberOf) { Remove-ADGroupMember -Identity $g -Members $Sam -Confirm:$false }
Set-ADUser $Sam -Description "Disabled $(Get-Date -Format yyyy-MM-dd) - offboarded"
Move-ADObject -Identity $user.DistinguishedName -TargetPath "OU=Disabled,OU=LabCorp,DC=lab,DC=local"
Write-Host "$Sam disabled, stripped of groups, and moved to Disabled OU."