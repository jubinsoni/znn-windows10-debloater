# Windows 10 PowerShell Debloater

A modular, PowerShell 5.1-compatible script (`Debloat-Windows10.ps1`) to safely remove pre-installed Windows 10 bloatware, reduce telemetry, and clean up the UI without breaking essential Windows features (Microsoft Store, Windows Update, Windows Security/Defender, Calculator, Notepad, Paint, etc.).

## Quick Start

1. Open **PowerShell as Administrator**.
2. Allow script execution for the current session if needed:
   ```powershell
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
   ```
3. Preview changes first (dry run, no changes made):
   ```powershell
   .\Debloat-Windows10.ps1 -Preset Balanced -WhatIf
   ```
4. Run interactively (shows a menu) or with a preset:
   ```powershell
   .\Debloat-Windows10.ps1
   # or
   .\Debloat-Windows10.ps1 -Preset Balanced
   ```

## Presets

| Preset | What it does |
| :--- | :--- |
| `Safe` | Removes common bloatware apps (keeps Xbox & OneDrive), disables telemetry registry policies, and disables telemetry scheduled tasks. |
| `Balanced` | Everything in `Safe`, plus disables Cortana/Bing Start search, disables non-essential telemetry services (`DiagTrack`, `dmwappushservice`, `MapsBroker`, `RetailDemo`, `Fax`, `RemoteRegistry`), and applies clean taskbar/Explorer tweaks. |
| `Aggressive` | Everything in `Balanced`, plus removes Xbox apps/Game DVR and uninstalls OneDrive. |

## Individual Flags

You can mix and match switches instead of using a preset:

- `-RemoveBloatApps` — Removes pre-installed UWP bloatware and provisioned packages.
- `-DisableTelemetry` — Disables advertising ID, diagnostic telemetry policies, tailored experiences, timeline/activity history, and silent app installs.
- `-DisableCortanaAndWebSearch` — Disables Cortana and Bing web search in the Start Menu.
- `-OptimizeServices` — Stops and disables non-essential telemetry/legacy services.
- `-DisableScheduledTasks` — Disables CEIP and telemetry scheduled tasks.
- `-ApplyUITweaks` — Shows file extensions, hides People/Task View/Meet Now/Cortana/News & Interests on the taskbar, and sets Search to icon-only.
- `-RemoveOneDrive` — Stops and uninstalls Microsoft OneDrive.
- `-KeepXbox` — Preserves Xbox apps and Game Bar.
- `-SkipRestorePoint` — Skips creating a System Restore Point before applying changes.
- `-WhatIf` — Previews all actions without modifying the system.
- `-LogPath <path>` — Custom path for the log file (defaults to `debloat_<timestamp>.log` in the script folder).

## Safety & Reversibility

- **System Restore Point:** Automatically attempts to create a restore point (`Before Windows 10 Debloat`) before making changes (unless `-SkipRestorePoint` or `-WhatIf` is used).
- **Logging:** Every action and warning is logged to `debloat_<timestamp>.log`.
- **Reinstalling Store Apps:** Any removed Microsoft Store app can be reinstalled later from the Microsoft Store.
