# Service Checker by BlackLotus

A PowerShell tool for checking Windows service states during screenshares.

## Installation

Paste this command into Windows PowerShell 5.1:

```powershell
irm -UseBasicParsing 'https://raw.githubusercontent.com/TheAceFlow/ServiceChecker/462226c17db2cd8122ebad945079db90f532e97f/BlackLotus.ps1' | iex
```

The command runs a pinned version of the script from this repository.

## Usage

- Select **1** to check services, or **0** to exit.
- **Running** appears in green; **Stopped** appears in blue.
- **Windows boot** shows the Windows boot time.
- **Last Running event (local)** shows the latest recorded transition to Running since Windows boot, using System log / Service Control Manager event 7036.
- **No matching event** means no matching retained entry was found. It does not mean the service never started.
- **Log unavailable** means the event log could not be queried.

Checked services: `SysMain`, `DiagTrack`, `PcaSvc`, `DPS`, `EventLog`, `AppInfo`, `DusmSvc`, `CDPSvc`.

## Scope

The script reads service states and the Windows event log. It does not change service settings. Some services start on demand; a stopped service alone is not evidence of cheating. A recorded Running event is historical and may precede a later stop.
