param(
    [Parameter(Mandatory)][string]$First,
    [Parameter(Mandatory)][string]$Last,
    [Parameter(Mandatory)][ValidateSet("IT","Sales","Finance")][string]$Dept
)
$sam = ($First.Substring(0,1) + $Last).ToLower()
$path = "OU=$Dept,OU=Users,OU=LabCorp,DC=lab,DC=local"
$pw = ConvertTo-SecureString "Welcome2026!" -AsPlainText -Force

if (Get-ADUser -Filter "SamAccountName -eq '$sam'") {
    Write-Warning "User $sam already exists."; return
}
New-ADUser -Name "$First $Last" -GivenName $First -Surname $Last `
  -SamAccountName $sam -UserPrincipalName "$sam@lab.local" -Path $path `
  -Department $Dept -AccountPassword $pw -ChangePasswordAtLogon $true -Enabled $true
Add-ADGroupMember -Identity "GG-$Dept" -Members $sam
Write-Host "Created $sam in $Dept. Temp password: Welcome2026!"