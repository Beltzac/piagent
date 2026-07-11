$base = "$env:USERPROFILE\piagent"
New-Item -ItemType Directory -Force -Path "$base\app" | Out-Null
New-Item -ItemType Directory -Force -Path "$base\services\com.pi.agent.service" | Out-Null

@{
    id = "com.pi.agent"
    version = "1.0.0"
    vendor = "Pi"
    type = "web"
    main = "index.html"
    title = "Pi Agent"
    icon = "icon.png"
} | ConvertTo-Json -Compress | Set-Content "$base\app\appinfo.json"

"<!doctype html><html><head><meta charset=utf-8><title>Pi Agent</title></head><body>Pi Agent</body></html>" | Set-Content "$base\app\index.html"

Write-Output "App files created"
Get-ChildItem -Recurse $base | ForEach-Object { $_.FullName }
