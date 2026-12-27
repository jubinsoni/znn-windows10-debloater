# Windows 10 PowerShell Debloater (Aggressive)

A PowerShell 5.1-compatible script (`Debloat-Windows10.ps1`) that runs in **Aggressive mode** to remove pre-installed Windows 10 bloatware, uninstall OneDrive, disable telemetry, disable Windows Update, and clean up the UI.

## Quick Start

1. Open **PowerShell as Administrator**.
2. Allow script execution for the current session if needed:
   ```powershell
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
   ```
3. Preview changes first (dry run, no changes made):
   ```powershell
   .\Debloat-Windows10.ps1 -WhatIf
   ```
4. Run the debloater:
   ```powershell
   .\Debloat-Windows10.ps1
   ```

## What It Does

- **Removes All Bloatware Apps:** Removes pre-installed Microsoft UWP bloatware/stubs (Cortana, Bing apps, Mail & Calendar, Alarms, Maps, People, Solitaire, Your Phone, Zune Music/Video, Paint 3D, 3D Viewer, Teams, Xbox apps, etc.) and third-party promotional apps (Candy Crush, Spotify, TikTok, Instagram, Facebook, Netflix, etc.) for all users and provisioned packages. Keeps Microsoft Store, Calculator, Notepad, classic Paint, Windows Security/Defender, and Snip & Sketch.
- **Disables Windows Update:** Disables Windows Update & Delivery Optimization policies, stops/disables `wuauserv`, `UsoSvc`, `BITS`, `DoSvc`, and `WaaSMedicSvc`, and disables `\Microsoft\Windows\WindowsUpdate\` and `\Microsoft\Windows\UpdateOrchestrator\` scheduled tasks.
- **Disables Telemetry & Tracking:** Disables diagnostic telemetry (`AllowTelemetry`), Advertising ID, tailored experiences, feedback notifications, Activity History/Timeline, app launch tracking, silent/suggested app installs, consumer features, Wi-Fi Sense, and Microsoft Edge Startup Boost / Background Mode.
- **Disables Cortana & Start Web Search:** Disables Cortana and Bing web search suggestions in the Start Menu.
- **Disables Background Services & Tasks:** Disables `DiagTrack`, `dmwappushservice`, `MapsBroker`, `RetailDemo`, `Fax`, `RemoteRegistry`, `OneSyncSvc`, `PhoneSvc`, `SEMgrSvc`, `SysMain`, `CDPSvc`/`CDPUserSvc`, `WpnService`/`WpnUserService`, `DPS`/`WdiServiceHost`/`WdiSystemHost`, `PcaSvc`, `SSDPSRV`/`fdPHost`/`FDResPub`/`lmhosts`, `TabletInputService`, `Spooler`, `LenovoSmartStandby`, `AMD Crash Defender Service`, plus CEIP/telemetry and `MicrosoftEdgeUpdate` scheduled tasks.
- **Applies UI & Explorer Tweaks:** Shows file extensions, hides Cortana/Task View/People/Meet Now/News & Interests on the taskbar, sets Search to icon-only, and disables Game DVR.
- **Removes OneDrive:** Stops and uninstalls Microsoft OneDrive and hides it from File Explorer.

## Options

- `-WhatIf` — Previews all actions without modifying the system.
- `-SkipRestorePoint` — Skips creating a System Restore Point before applying changes.
- `-LogPath <path>` — Custom path for the log file (defaults to `debloat_<timestamp>.log` in the script folder).

## Safety & Reversibility

- **System Restore Point:** Automatically attempts to create a restore point (`Before Windows 10 Debloat`) before making changes (unless `-SkipRestorePoint` or `-WhatIf` is used).
- **Logging:** Every action and warning is logged to `debloat_<timestamp>.log`.
