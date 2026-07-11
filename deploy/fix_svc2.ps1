$base = "$env:USERPROFILE\piagent\services\com.pi.agent.service"
$svc = Get-Content "$base\services.json" -Raw | ConvertFrom-Json
$hash = @{
    id = "com.pi.agent.service"
    engine = "node"
    services = $svc.services
}
$hash | ConvertTo-Json -Compress -Depth 4 | Set-Content "$base\services.json"
Write-Output "Fixed services.json:"
Get-Content "$base\services.json"
