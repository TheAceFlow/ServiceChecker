[CmdletBinding()]
param([switch]$Check, [switch]$NoAnimation, [switch]$DeviceCheck)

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

function Get-LotusDeviceInfo {
    $issues = @()
    $system = $null
    $product = $null
    $bios = $null
    foreach ($class in 'Win32_ComputerSystem','Win32_ComputerSystemProduct','Win32_BIOS') {
        try {
            $value = Get-CimInstance -ClassName $class -ErrorAction Stop
            switch ($class) {
                'Win32_ComputerSystem' { $system = $value }
                'Win32_ComputerSystemProduct' { $product = $value }
                'Win32_BIOS' { $bios = $value }
            }
        } catch { $issues += ($class + ': ' + $_.Exception.Message) }
    }
    # Firmware UUID is an identifier, not a unique or tamper-proof fingerprint.
    $hwid = 'Unavailable'
    $uuid = ([string]$product.UUID).Trim()
    $parsed = [guid]::Empty
    if ([guid]::TryParse($uuid, [ref]$parsed) -and $parsed -ne [guid]::Empty -and $parsed.ToString() -ne 'ffffffff-ffff-ffff-ffff-ffffffffffff') {
        $hwid = $parsed.ToString().ToUpperInvariant()
    }
    $evidence = @()
    $fields = [ordered]@{
        Manufacturer = [string]$system.Manufacturer
        Model = [string]$system.Model
        ProductVendor = [string]$product.Vendor
        ProductName = [string]$product.Name
        BIOSManufacturer = [string]$bios.Manufacturer
        BIOSVersion = [string]$bios.SMBIOSBIOSVersion
    }
    foreach ($entry in $fields.GetEnumerator()) {
        if ($entry.Value -match '(?i)VMware|VirtualBox|innotek|QEMU|KVM|Xen|Parallels|HVM domU|Amazon EC2|Google Compute Engine|OpenStack|Nutanix|Bochs' -or
            ($entry.Key -in 'Model','ProductName' -and $entry.Value -match '(?i)^Virtual Machine$|^Virtual Platform$')) {
            $evidence += ($entry.Key + ': ' + $entry.Value)
        }
    }
    $verdict = 'No known guest indicators found'
    if ($issues.Count) { $verdict = 'Inconclusive - incomplete checks' }
    if ($evidence.Count) { $verdict = 'VM guest indicators found' }
    [pscustomobject]@{
        HWID = $hwid
        HWIDSource = 'SMBIOS system UUID (Win32_ComputerSystemProduct)'
        Manufacturer = $fields.Manufacturer
        Model = $fields.Model
        VMResult = $verdict
        Evidence = @($evidence)
        HypervisorPresent = $(if ($null -ne $system) { $system.HypervisorPresent } else { $null })
        Issues = @($issues)
    }
}

function Show-LotusDeviceInfo {
    $info = Get-LotusDeviceInfo
    Write-Host ('HWID: ' + $info.HWID) -ForegroundColor Cyan
    Write-Host ('Source: ' + $info.HWIDSource) -ForegroundColor Gray
    Write-Host 'Firmware UUID can be missing, duplicated or changed. It is not proof of identity.' -ForegroundColor Gray
    Write-Host ('Manufacturer: ' + $info.Manufacturer)
    Write-Host ('Model: ' + $info.Model)
    Write-Host ('VM check: ' + $info.VMResult) -ForegroundColor Yellow
    foreach ($item in $info.Evidence) { Write-Host ('  Indicator: ' + $item) -ForegroundColor Yellow }
    if ($null -ne $info.HypervisorPresent) {
        Write-Host ('Hypervisor present: ' + $info.HypervisorPresent) -ForegroundColor Gray
    }
    Write-Host 'A hypervisor may be used by Hyper-V / VBS on a physical PC; it alone does not prove a VM guest.' -ForegroundColor Gray
    Write-Host 'This checks the current Windows environment, not other installed or running VMs. No indicators does not rule out a VM.' -ForegroundColor Gray
    foreach ($item in $info.Issues) { Write-Host ('  Check unavailable: ' + $item) -ForegroundColor Yellow }
}


if ($DeviceCheck) { Get-LotusDeviceInfo; return }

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
    Write-Host '  [2] HWID and VM guest indicators' -ForegroundColor White
    Write-Host '  [0] Exit' -ForegroundColor Gray
    $choice = Read-Host '  Select'
    if ($null -eq $choice -or [Console]::IsInputRedirected -and $choice -eq '') { return }
    switch ($choice.Trim()) {
        '0' { return }
        '1' {
            Show-LotusServiceStatus
            Write-Host 'Service states are observations. Some services start on demand.' -ForegroundColor Gray
        }
        '2' { Show-LotusDeviceInfo }
        default { Write-Host 'Choose 1, 2 or 0.' -ForegroundColor Yellow }
    }
}




