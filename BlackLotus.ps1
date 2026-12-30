[CmdletBinding()]
param([switch]$Check, [switch]$NoAnimation)

function Get-LotusServiceStatus {
    $names = 'SysMain', 'DiagTrack', 'PcaSvc', 'DPS', 'EventLog', 'AppInfo', 'DusmSvc', 'CDPSvc'
    foreach ($name in $names) {
        try {
            $service = Get-Service -Name $name -ErrorAction Stop
            [pscustomobject]@{ Service = $name; Status = [string]$service.Status; Detail = '' }
        }
        catch {
            $status = 'Query failed'
            if ($_.FullyQualifiedErrorId -like 'NoServiceFoundForGivenName,*') {
                $status = 'Not found'
            }
            [pscustomobject]@{ Service = $name; Status = $status; Detail = $_.Exception.Message }
        }
    }
}

if ($Check) {
    Get-LotusServiceStatus
    return
}

$lotus = @'
                    /\
             .     /  \     .
          .-' \   /    \   / '-.
        _/     \_/      \_/     \_
       <        \   /\   /        >
        '-._     \_/  \_/     _.-'
            '-----\____/-----'
'@

foreach ($line in ($lotus -split '\r?\n')) {
    Write-Host $line -ForegroundColor Magenta
    if (-not $NoAnimation -and -not [Console]::IsOutputRedirected) {
        Start-Sleep -Milliseconds 70
    }
}
Write-Host '              B L A C K   L O T U S' -ForegroundColor White
Write-Host '                Screenshare tools' -ForegroundColor Gray

while ($true) {
    Write-Host ''
    Write-Host '  [1] Check Windows services' -ForegroundColor White
    Write-Host '  [0] Exit' -ForegroundColor Gray
    $choice = Read-Host '  Select'
    if ($null -eq $choice -or [Console]::IsInputRedirected -and $choice -eq '') { return }
    switch ($choice.Trim()) {
        '0' { return }
        '1' {
            Get-LotusServiceStatus | Format-Table -AutoSize -Wrap Service, Status, Detail | Out-Host
            Write-Host 'Service states are observations. Some services start on demand.' -ForegroundColor Gray
        }
        default { Write-Host 'Choose 1 or 0.' -ForegroundColor Yellow }
    }
}
