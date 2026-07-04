# MCP streamable-http test harness (PS 5.1 safe; UTF-8 via file args).
# Usage:
#   .\test_mcp.ps1 -BaseUrl http://localhost:8002/mcp
#   .\test_mcp.ps1 -BaseUrl http://localhost:8008/mcp -CallTool ssl_search -CallArgsFile .\args.json
param(
    [Parameter(Mandatory=$true)][string]$BaseUrl,
    [string]$CallTool = "",
    [string]$CallArgs = "{}",
    [string]$CallArgsFile = "",
    [int]$TimeoutSec = 90
)

$ErrorActionPreference = "Stop"

function Parse-Sse([string]$content) {
    $json = $null
    foreach ($line in ($content -split "`n")) {
        $t = $line.Trim()
        if ($t.StartsWith("data:")) {
            $payload = $t.Substring(5).Trim()
            if ($payload -and $payload -ne "[DONE]") { $json = $payload }
        }
    }
    if (-not $json) {
        $c = $content.Trim()
        if ($c.StartsWith("{") -or $c.StartsWith("[")) { $json = $c }
    }
    if ($json) { return ($json | ConvertFrom-Json) }
    return $null
}

$hdr = @{ "Accept" = "application/json, text/event-stream" }

# 1) initialize
$initBody = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"harness","version":"1.0"}}}'
$initResp = Invoke-WebRequest -Uri $BaseUrl -Method Post -Body $initBody -ContentType "application/json" -Headers $hdr -TimeoutSec $TimeoutSec
$sid = $initResp.Headers["mcp-session-id"]
if ($sid -is [array]) { $sid = $sid[0] }
$initObj = Parse-Sse $initResp.Content
$srv = $initObj.result.serverInfo
Write-Output ("SERVER: {0} v{1} | session={2}" -f $srv.name, $srv.version, ($sid -ne $null))

$hdr2 = @{ "Accept" = "application/json, text/event-stream" }
if ($sid) { $hdr2["mcp-session-id"] = $sid }

# 2) notifications/initialized
try {
    Invoke-WebRequest -Uri $BaseUrl -Method Post -Body '{"jsonrpc":"2.0","method":"notifications/initialized"}' -ContentType "application/json" -Headers $hdr2 -TimeoutSec $TimeoutSec | Out-Null
} catch {}

# 3) tools/list
$listResp = Invoke-WebRequest -Uri $BaseUrl -Method Post -Body '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' -ContentType "application/json" -Headers $hdr2 -TimeoutSec $TimeoutSec
$listObj = Parse-Sse $listResp.Content
$tools = $listObj.result.tools
Write-Output ("TOOLS ({0}): {1}" -f $tools.Count, (($tools | ForEach-Object { $_.name }) -join ", "))

# 4) optional tools/call
if ($CallTool -ne "") {
    if ($CallArgsFile -ne "") { $CallArgs = Get-Content -Path $CallArgsFile -Raw -Encoding UTF8 }
    # ConvertTo-Json escapes non-ASCII to \uXXXX, so the wire body stays ASCII-safe.
    $callBody = @{ jsonrpc="2.0"; id=3; method="tools/call"; params=@{ name=$CallTool; arguments=($CallArgs | ConvertFrom-Json) } } | ConvertTo-Json -Depth 10 -Compress
    $callResp = Invoke-WebRequest -Uri $BaseUrl -Method Post -Body $callBody -ContentType "application/json" -Headers $hdr2 -TimeoutSec $TimeoutSec
    $callObj = Parse-Sse $callResp.Content
    if ($callObj.error) {
        Write-Output ("CALL {0} -> ERROR: {1}" -f $CallTool, $callObj.error.message)
    } else {
        $txt = ($callObj.result.content | ForEach-Object { $_.text }) -join "`n"
        if (-not $txt) { $txt = ($callObj.result | ConvertTo-Json -Depth 8 -Compress) }
        if ($txt.Length -gt 700) { $txt = $txt.Substring(0,700) + " ...[truncated]" }
        Write-Output ("CALL {0} -> OK:" -f $CallTool)
        Write-Output $txt
    }
}
