# Service Checker by TheAceFlow (BlackLotus)

A PowerShell tool for checking Windows service states during screenshares.

## Installation

Paste this command into Windows PowerShell 5.1:

```powershell
irm -UseBasicParsing 'https://raw.githubusercontent.com/TheAceFlow/ServiceChecker/main/BlackLotus.ps1' | iex
```

The command runs the latest version of the script from this repository.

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


## Device check

Select **2** for the firmware HWID and VM guest indicators. The HWID is the SMBIOS system UUID, displayed locally; no data is uploaded. It may be absent, duplicated or changed and is not proof of identity.

The VM check reports matching manufacturer, model, product and BIOS strings, plus any failed queries. Hypervisor presence is shown separately because Hyper-V / VBS can run on physical PCs. It checks whether the current Windows environment has known VM guest indicators; it does not inventory other VMs. No indicators does not exclude virtualization, and a VM indicator alone is not evidence of cheating.

For structured local output: `& .\BlackLotus.ps1 -DeviceCheck`.
