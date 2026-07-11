$base = "$env:USERPROFILE\piagent\services\com.pi.agent.service"

# package.json
@{
    name = "com.pi.agent.service"
    version = "1.0.0"
    main = "service.js"
} | ConvertTo-Json -Compress | Set-Content "$base\package.json"

# services.json
@{
    services = @(
        @{
            name = "com.pi.agent.service"
            description = "Pi Agent background service - HTTP bridge to Luna bus"
            commands = @(
                @{ name = "start"; description = "Start HTTP bridge"; public = $true }
                @{ name = "setup"; description = "Create persistent activity"; public = $true }
                @{ name = "luna"; description = "Proxy Luna bus call"; public = $true }
            )
        }
    )
} | ConvertTo-Json -Compress -Depth 4 | Set-Content "$base\services.json"

Write-Output "Service files created"
Get-ChildItem -Recurse $base | ForEach-Object { $_.FullName }
