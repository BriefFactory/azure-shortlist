param([Parameter(Mandatory)][string]$Prefix)
$ErrorActionPreference = 'Stop'
$group = "$Prefix-network"
$gateway = az network public-ip show -g $group -n gateway --query ipAddress -o tsv
if ($LASTEXITCODE -ne 0 -or !$gateway) { throw 'Gateway IP unavailable' }
$access = az sql server show -g $group -n "${Prefix}sql3" --query publicNetworkAccess -o tsv
if ($access -ne 'Disabled') { throw 'SQL public access must be disabled' }
$nic = az network nic list -g $group --query "[?name=='web' || name=='api'].ipConfigurations[].{name:name,private:privateIPAddress,public:publicIPAddress.id}" -o json | ConvertFrom-Json
if ($nic.Count -ne 2 -or ($nic | Where-Object public)) { throw 'Check the VM network interfaces' }
"Public SQL access = $access"
$nic | Format-Table
foreach ($path in @('/health','/')) {
    $response = Invoke-WebRequest "http://$gateway$path" -TimeoutSec 12
    $body = [Text.Encoding]::UTF8.GetString($response.RawContentStream.ToArray())
    "$path HTTP $($response.StatusCode) $body"
    if ($path -eq '/' -and $body -ne 'Private SQL network check passed') { throw 'Private path failed' }
}
