[CmdletBinding()]
param([switch]$Check, [switch]$NoAnimation)

function Get-LotusServiceStatus {
    $names = 'SysMain', 'DiagTrack', 'PcaSvc', 'DPS', 'EventLog', 'AppInfo', 'DusmSvc', 'CDPSvc'
    $metadata = @{}
    try {
        $filter = ($names | ForEach-Object { "Name='$_'" }) -join ' OR '
        Get-CimInstance Win32_Service -Filter $filter -ErrorAction Stop |
            ForEach-Object { $metadata[$_.Name] = $_ }
    } catch { }
    foreach ($name in $names) {
        try {
            $service = Get-Service -Name $name -ErrorAction Stop
            $started = '-'
            $entry = $metadata[$name]
            if ($service.Status -eq 'Running') {
                $started = 'Unavailable'
                if ($entry -and $entry.ProcessId -gt 0 -and $entry.ServiceType -match 'Own Process') {
                    try {
                        $process = Get-Process -Id $entry.ProcessId -ErrorAction Stop
                        $started = $process.StartTime.ToString('yyyy-MM-dd HH:mm:ss zzz')
                    } catch { }
                }
            }
            [pscustomobject]@{ Service = $name; Status = [string]$service.Status; ProcessStart = $started; Detail = '' }
        }
        catch {
            $status = 'Query failed'
            if ($_.FullyQualifiedErrorId -like 'NoServiceFoundForGivenName,*') {
                $status = 'Not found'
            }
            [pscustomobject]@{ Service = $name; Status = $status; ProcessStart = '-'; Detail = $_.Exception.Message }
        }
    }
}

function Show-LotusServiceStatus {
    try {
        $boot = (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime
        Write-Host ("Windows boot: " + $boot.ToString('yyyy-MM-dd HH:mm:ss zzz')) -ForegroundColor Cyan
    } catch {
        Write-Host 'Windows boot: unavailable' -ForegroundColor Yellow
    }
    Write-Host ('{0,-12} {1,-14} {2}' -f 'Service', 'Status', 'Process started (local)')
    foreach ($row in (Get-LotusServiceStatus)) {
        $color = switch ($row.Status) {
            'Running' { 'Green' }
            'Stopped' { 'Blue' }
            default { 'Yellow' }
        }
        Write-Host ('{0,-12} ' -f $row.Service) -NoNewline
        Write-Host ('{0,-14} ' -f $row.Status) -ForegroundColor $color -NoNewline
        Write-Host $row.ProcessStart
        if ($row.Detail) { Write-Host ('  ' + $row.Detail) -ForegroundColor Gray }
    }
    Write-Host 'Start times refer to dedicated service processes. Shared process times are omitted.' -ForegroundColor Gray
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
Write-Host '               S E R V I C E   C H E C K E R' -ForegroundColor White
Write-Host '                       by BlackLotus' -ForegroundColor Gray

while ($true) {
    Write-Host ''
    Write-Host '  [1] Check Windows services' -ForegroundColor White
    Write-Host '  [0] Exit' -ForegroundColor Gray
    $choice = Read-Host '  Select'
    if ($null -eq $choice -or [Console]::IsInputRedirected -and $choice -eq '') { return }
    switch ($choice.Trim()) {
        '0' { return }
        '1' {
            Show-LotusServiceStatus
            Write-Host 'Service states are observations. Some services start on demand.' -ForegroundColor Gray
        }
        default { Write-Host 'Choose 1 or 0.' -ForegroundColor Yellow }
    }
}
