#Requires -Version 5.1
<#
.SYNOPSIS
  Task wall-clock duration for the current agent turn.

.DESCRIPTION
  Start - store UTC start time.
  End   - elapsed time since Start.
#>
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Start', 'End')]
    [string]$Action,

    [string]$WorkspaceRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)

$ErrorActionPreference = 'Stop'

$StatePath = Join-Path $WorkspaceRoot '.cursor\task-metrics.state.json'

function Format-Duration {
    param([TimeSpan]$Span)

    $totalSec = [int][Math]::Round($Span.TotalSeconds)
    if ($totalSec -lt 1) {
        return ('{0}ms' -f [int][Math]::Round($Span.TotalMilliseconds))
    }

    $hours = [int][Math]::Floor($Span.TotalHours)
    $minutes = [int][Math]::Floor(($Span.TotalMinutes) - ($hours * 60))
    $seconds = $totalSec - ($hours * 3600) - ($minutes * 60)

    if ($hours -gt 0) {
        return ('{0}h {1}m {2}s' -f $hours, $minutes, $seconds)
    }
    if ($minutes -gt 0) {
        return ('{0}m {1}s' -f $minutes, $seconds)
    }
    return ('{0}s' -f $seconds)
}

switch ($Action) {
    'Start' {
        $state = [ordered]@{
            startedAtUtc  = (Get-Date).ToUniversalTime().ToString('o')
            workspaceRoot = $WorkspaceRoot
        }

        $stateDir = Split-Path $StatePath -Parent
        if (-not (Test-Path $stateDir)) {
            New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
        }

        $state | ConvertTo-Json | Set-Content -Path $StatePath -Encoding UTF8
        Write-Output 'METRICS_START_OK'
    }

    'End' {
        if (-not (Test-Path $StatePath)) {
            Write-Output 'METRICS_NO_START'
            exit 1
        }

        $state = Get-Content -Path $StatePath -Raw -Encoding UTF8 | ConvertFrom-Json
        $startedAt = [datetime]::Parse($state.startedAtUtc, $null, [Globalization.DateTimeStyles]::RoundtripKind)
        $elapsed = (Get-Date).ToUniversalTime() - $startedAt

        $durationText = Format-Duration -Span $elapsed
        Write-Output ("ELAPSED={0}" -f $durationText)
    }
}
