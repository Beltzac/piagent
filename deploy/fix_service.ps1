$base = "$env:USERPROFILE\piagent\services\com.pi.agent.service"
$svc = Get-Content "$base\services.json" -Raw | ConvertFrom-Json
# Add engine if missing
$hash = @{
    engine = "node"
    services = $svc.services
}
$hash | ConvertTo-Json -Compress -Depth 4 | Set-Content "$base\services.json"
Write-Output "Fixed:"
Get-Content "$base\services.json"
