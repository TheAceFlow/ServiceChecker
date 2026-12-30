[CmdletBinding()]
param([switch]$Check, [switch]$NoAnimation)

function Get-LotusServiceStatus {
    $names = 'SysMain', 'DiagTrack', 'PcaSvc', 'DPS', 'EventLog', 'AppInfo', 'DusmSvc', 'CDPSvc'
    $lastStart = @{}
    $logStatus = 'No matching event'
    try {
        $boot = (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime
        $filter = @{ LogName='System'; ProviderName='Service Control Manager'; Id=7036; StartTime=$boot }
        Get-WinEvent -FilterHashtable $filter -ErrorAction Stop | ForEach-Object {
            $event = $_
            $data = ([xml]$event.ToXml()).Event.EventData
            $hex = [string]$data.Binary
            if ($hex -match '^(?:[0-9a-fA-F]{4})+$') {
                $bytes = [byte[]]::new($hex.Length / 2)
                for ($i=0; $i -lt $bytes.Length; $i++) {
                    $bytes[$i] = [Convert]::ToByte($hex.Substring(2*$i, 2), 16)
                }
                $payload = [Text.Encoding]::Unicode.GetString($bytes).TrimEnd([char]0)
                if ($payload -match '^([^/]+)/4$') {
                    $name = $Matches[1]
                    if ($name -in $names -and -not $lastStart.ContainsKey($name)) {
                        $lastStart[$name] = $event.TimeCreated
                    }
                }
            }
        }
    } catch {
        if ($_.FullyQualifiedErrorId -notlike 'NoMatchingEventsFound,*') {
            $logStatus = 'Log unavailable'
        }
    }
    foreach ($name in $names) {
        try {
            $service = Get-Service -Name $name -ErrorAction Stop
            $started = $logStatus
            if ($lastStart.ContainsKey($name)) {
                $started = $lastStart[$name].ToString('yyyy-MM-dd HH:mm:ss zzz')
            }
            [pscustomobject]@{ Service = $name; Status = [string]$service.Status; LastRunningEvent = $started; Detail = '' }
        }
        catch {
            $status = 'Query failed'
            if ($_.FullyQualifiedErrorId -like 'NoServiceFoundForGivenName,*') {
                $status = 'Not found'
            }
            [pscustomobject]@{ Service = $name; Status = $status; LastRunningEvent = '-'; Detail = $_.Exception.Message }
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
    Write-Host ('{0,-12} {1,-14} {2}' -f 'Service', 'Status', 'Last Running event (local)')
    foreach ($row in (Get-LotusServiceStatus)) {
        $color = switch ($row.Status) {
            'Running' { 'Green' }
            'Stopped' { 'Blue' }
            default { 'Yellow' }
        }
        Write-Host ('{0,-12} ' -f $row.Service) -NoNewline
        Write-Host ('{0,-14} ' -f $row.Status) -ForegroundColor $color -NoNewline
        Write-Host $row.LastRunningEvent
        if ($row.Detail) { Write-Host ('  ' + $row.Detail) -ForegroundColor Gray }
    }
    Write-Host 'Source: System log, Service Control Manager event 7036, since Windows boot.' -ForegroundColor Gray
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
Write-Host '                       by TheAceFlow (BlackLotus)' -ForegroundColor Gray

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



