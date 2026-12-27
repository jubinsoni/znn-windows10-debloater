<#
.SYNOPSIS
    Aggressive Windows 10 debloater script for PowerShell 5.1+.

.DESCRIPTION
    Aggressively removes pre-installed bloatware apps (including Xbox apps),
    uninstalls OneDrive, disables telemetry and diagnostic tracking, disables
    Cortana/Bing web search in Start, disables Windows Update services/tasks/policies,
    disables non-essential background services and scheduled tasks, and applies
    clean Explorer/UI tweaks.

    Supports -WhatIf (dry run), -Confirm, logging, and automatic System Restore Point creation.

.PARAMETER SkipRestorePoint
    Skip creating a System Restore Point before making changes.

.PARAMETER LogPath
    Custom path for the execution log file. Defaults to a timestamped log in the script directory.

.EXAMPLE
    .\Debloat-Windows10.ps1 -WhatIf
    Preview all aggressive debloat changes without modifying the system.

.EXAMPLE
    .\Debloat-Windows10.ps1
    Run the aggressive Windows 10 debloater (creates a restore point first).
#>

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [switch]$SkipRestorePoint,

    [string]$LogPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

#region Logging & Helpers
if (-not $LogPath) {
    $scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
    $timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $LogPath = Join-Path -Path $scriptDir -ChildPath "debloat_$timestamp.log"
}

function Write-Log {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [ValidateSet('INFO', 'WARN', 'ERROR', 'SUCCESS')]
        [string]$Level = 'INFO'
    )

    $entry = "[{0}] [{1}] {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    $color = switch ($Level) {
        'INFO'    { 'Gray' }
        'WARN'    { 'Yellow' }
        'ERROR'   { 'Red' }
        'SUCCESS' { 'Green' }
    }
    Write-Host $entry -ForegroundColor $color
    if ($WhatIfPreference) {
        return
    }
    try {
        Add-Content -Path $LogPath -Value $entry -Encoding UTF8 -WhatIf:$false -ErrorAction Stop
    }
    catch {
        # Ignore logging write failures if path is read-only
    }
}

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Set-RegistryValueSafe {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [string]$Name,

        [Parameter(Mandatory = $true)]
        $Value,

        [ValidateSet('DWord', 'String', 'ExpandString', 'QWord')]
        [string]$Type = 'DWord'
    )

    if ($PSCmdlet.ShouldProcess("$Path\$Name", "Set $Type = $Value")) {
        try {
            if (-not (Test-Path -Path $Path)) {
                New-Item -Path $Path -Force -ErrorAction Stop | Out-Null
            }
            New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Type -Force -ErrorAction Stop | Out-Null
            Write-Log "Registry set: $Path\$Name = $Value" 'INFO'
        }
        catch {
            Write-Log "Failed to set registry $Path\$Name : $($_.Exception.Message)" 'WARN'
        }
    }
}

function New-SafetyRestorePoint {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    if ($SkipRestorePoint) {
        Write-Log 'Skipping System Restore Point creation (-SkipRestorePoint specified).' 'WARN'
        return
    }

    if ($PSCmdlet.ShouldProcess('System Restore', 'Create Restore Point "Before Windows 10 Debloat"')) {
        try {
            Write-Log 'Creating System Restore Point...' 'INFO'
            Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
            Checkpoint-Computer -Description 'Before Windows 10 Debloat' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
            Write-Log 'System Restore Point created successfully.' 'SUCCESS'
        }
        catch {
            Write-Log "Could not create System Restore Point (it may be disabled or created recently): $($_.Exception.Message)" 'WARN'
        }
    }
}
#endregion

#region Debloat Modules
function Invoke-RemoveBloatApps {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Log '--- Starting Aggressive Bloatware App Removal ---' 'INFO'

    # Remove all preinstalled bloatware & promotional apps (keeps Store, Calculator, Notepad, Paint, Defender, Snip & Sketch)
    $bloatApps = @(
        # Microsoft bloat / stubs / bundled apps
        'Microsoft.3DBuilder'
        'Microsoft.549981C3F5F10' # Cortana app
        'Microsoft.Advertising.Xaml'
        'Microsoft.BingFinance'
        'Microsoft.BingFoodAndDrink'
        'Microsoft.BingHealthAndFitness'
        'Microsoft.BingNews'
        'Microsoft.BingSports'
        'Microsoft.BingTranslator'
        'Microsoft.BingTravel'
        'Microsoft.BingWeather'
        'Microsoft.CommsPhone'
        'Microsoft.ConnectivityStore'
        'Microsoft.GetHelp'
        'Microsoft.Getstarted'
        'Microsoft.Messaging'
        'Microsoft.Microsoft3DViewer'
        'Microsoft.MicrosoftOfficeHub'
        'Microsoft.MicrosoftPowerBIForWindows'
        'Microsoft.MicrosoftSolitaireCollection'
        'Microsoft.MinecraftUWP'
        'Microsoft.MixedReality.Portal'
        'Microsoft.MSPaint' # Paint 3D (classic Win32 mspaint.exe remains)
        'Microsoft.NetworkSpeedTest'
        'Microsoft.News'
        'Microsoft.Office.OneNote'
        'Microsoft.Office.Sway'
        'Microsoft.OneConnect'
        'Microsoft.People'
        'Microsoft.Print3D'
        'Microsoft.SkypeApp'
        'Microsoft.Todos'
        'Microsoft.Wallet'
        'Microsoft.Whiteboard'
        'Microsoft.WindowsAlarms'
        'Microsoft.WindowsCommunicationsApps' # Mail and Calendar
        'Microsoft.WindowsFeedbackHub'
        'Microsoft.WindowsMaps'
        'Microsoft.WindowsSoundRecorder'
        'Microsoft.YourPhone'
        'Microsoft.ZuneMusic'
        'Microsoft.ZuneVideo'
        'MicrosoftTeams'
        'MSTeams'

        # Xbox & gaming bloat
        'Microsoft.XboxApp'
        'Microsoft.XboxGameOverlay'
        'Microsoft.XboxGamingOverlay'
        'Microsoft.XboxIdentityProvider'
        'Microsoft.XboxSpeechToTextOverlay'
        'Microsoft.Xbox.TCUI'

        # Third-party promotional / stub apps
        '*.CandyCrush*'
        '*.BubbleWitch3Saga'
        '*.DisneyMagicKingdoms'
        '*.FarmVille2CountryEscape'
        '*.HiddenCityMysteryofShadows'
        '*.MarchofEmpires'
        '*.SlingTV'
        '*.Twitter'
        '*ActiproSoftwareLLC*'
        '*AdobePhotoshopExpress*'
        '*Asphalt*'
        '*DolbyAccess*'
        '*DrawboardPDF*'
        '*Duolingo*'
        '*EclipseManager*'
        '*Facebook*'
        '*Flipboard*'
        '*Instagram*'
        '*Keeper*'
        '*King.com*'
        '*Netflix*'
        '*NYTCrossword*'
        '*PandoraMediaInc*'
        '*PhototasticCollage*'
        '*PicsArt*'
        '*Plex*'
        '*Polarr*'
        '*Roblox*'
        '*RoyalRevolt*'
        '*Shazam*'
        '*SpotifyAB.SpotifyMusic*'
        '*TikTok*'
        '*Viber*'
        '*WinZip*'
        '*Wunderlist*'
    )

    $isAdmin = Test-IsAdministrator
    $allInstalled = if ($isAdmin) {
        @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue)
    }
    else {
        Write-Log 'Not running as Administrator: checking current-user AppxPackages only (provisioned packages require elevation).' 'WARN'
        @(Get-AppxPackage -ErrorAction SilentlyContinue)
    }

    $allProvisioned = if ($isAdmin) {
        @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
    }
    else {
        @()
    }

    $matchedInstalled = @{}
    $matchedProvisioned = @{}

    foreach ($pattern in $bloatApps) {
        foreach ($pkg in ($allInstalled | Where-Object { $_.Name -like $pattern })) {
            if (-not $matchedInstalled.ContainsKey($pkg.PackageFullName)) {
                $matchedInstalled[$pkg.PackageFullName] = $pkg
                if ($PSCmdlet.ShouldProcess($pkg.Name, 'Remove AppxPackage')) {
                    try {
                        if ($isAdmin) {
                            Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop
                        }
                        else {
                            Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop
                        }
                        Write-Log "Removed AppxPackage: $($pkg.Name)" 'SUCCESS'
                    }
                    catch {
                        Write-Log "Could not remove AppxPackage $($pkg.Name): $($_.Exception.Message)" 'WARN'
                    }
                }
            }
        }

        foreach ($prov in ($allProvisioned | Where-Object { $_.DisplayName -like $pattern })) {
            if (-not $matchedProvisioned.ContainsKey($prov.PackageName)) {
                $matchedProvisioned[$prov.PackageName] = $prov
                if ($PSCmdlet.ShouldProcess($prov.DisplayName, 'Remove Provisioned AppxPackage')) {
                    try {
                        Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction Stop | Out-Null
                        Write-Log "Removed Provisioned Package: $($prov.DisplayName)" 'SUCCESS'
                    }
                    catch {
                        Write-Log "Could not remove Provisioned Package $($prov.DisplayName): $($_.Exception.Message)" 'WARN'
                    }
                }
            }
        }
    }
}

function Invoke-DisableTelemetry {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Log '--- Disabling Telemetry & Privacy Tracking ---' 'INFO'

    # Diagnostic data / Telemetry (0 = Security/Off on Enterprise, 1 = Basic on Home/Pro)
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' -Name 'AllowTelemetry' -Value 0
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' -Name 'AllowTelemetry' -Value 0

    # Advertising ID
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' -Name 'DisabledByGroupPolicy' -Value 1
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo' -Name 'Enabled' -Value 0

    # Tailored experiences & Feedback
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy' -Name 'TailoredExperiencesWithDiagnosticDataEnabled' -Value 0
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Siuf\Rules' -Name 'NumberOfSIUFInPeriod' -Value 0
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' -Name 'DoNotShowFeedbackNotifications' -Value 1

    # Activity History / Timeline
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'EnableActivityFeed' -Value 0
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'PublishUserActivities' -Value 0
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'UploadUserActivities' -Value 0

    # App launch tracking
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'Start_TrackProgs' -Value 0

    # Disable silent app installs, preinstalled app suggestions, and Windows tips
    $cdmPath = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    $cdmKeys = @(
        'ContentDeliveryAllowed'
        'OemPreInstalledAppsEnabled'
        'PreInstalledAppsEnabled'
        'PreInstalledAppsEverEnabled'
        'SilentInstalledAppsEnabled'
        'SoftLandingEnabled'
        'SubscribedContent-310093Enabled'
        'SubscribedContent-338387Enabled'
        'SubscribedContent-338388Enabled'
        'SubscribedContent-338389Enabled'
        'SubscribedContent-338393Enabled'
        'SubscribedContent-353694Enabled'
        'SubscribedContent-353696Enabled'
        'SystemPaneSuggestionsEnabled'
    )
    foreach ($key in $cdmKeys) {
        Set-RegistryValueSafe -Path $cdmPath -Name $key -Value 0
    }

    # Disable Cloud Content / Consumer Features
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name 'DisableWindowsConsumerFeatures' -Value 1
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name 'DisableSoftLanding' -Value 1

    # Disable Wi-Fi Sense
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Microsoft\WcmSvc\wifinetworkmanager\config' -Name 'AutoConnectAllowedOEM' -Value 0

    # Disable Microsoft Edge Startup Boost & Background Mode
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'StartupBoostEnabled' -Value 0
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'BackgroundModeEnabled' -Value 0
}

function Invoke-DisableCortanaAndWebSearch {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Log '--- Disabling Cortana & Start Menu Web Search ---' 'INFO'

    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' -Name 'AllowCortana' -Value 0
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' -Name 'DisableWebSearch' -Value 1
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' -Name 'ConnectedSearchUseWeb' -Value 0
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Search' -Name 'BingSearchEnabled' -Value 0
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Search' -Name 'CortanaConsent' -Value 0
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\Explorer' -Name 'DisableSearchBoxSuggestions' -Value 1
}

function Invoke-OptimizeServices {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Log '--- Disabling Non-Essential Telemetry & Background Services ---' 'INFO'

    $servicesToDisable = @(
        # Telemetry & legacy bloat
        'DiagTrack'         # Connected User Experiences and Telemetry
        'dmwappushservice'  # Device Management Wireless Application Protocol Push
        'MapsBroker'        # Downloaded Maps Manager
        'RetailDemo'        # Retail Demo Service
        'Fax'               # Fax Service
        'RemoteRegistry'    # Remote Registry

        # Unused sync, niche & SSD optimization
        'OneSyncSvc'        # Sync Host (Mail, Calendar, People)
        'PhoneSvc'          # Phone Service (Phone Link / telephony)
        'SEMgrSvc'          # Payments and NFC/SE Manager
        'SysMain'           # Superfetch (background RAM preloading)

        # Connected devices & notifications
        'CDPSvc'            # Connected Devices Platform Service (Nearby Sharing / Phone Link)
        'CDPUserSvc'        # Connected Devices Platform User Service template
        'WpnService'        # Windows Push Notifications System Service
        'WpnUserService'    # Windows Push Notifications User Service template

        # Diagnostics & compatibility
        'DPS'               # Diagnostic Policy Service
        'WdiServiceHost'    # Diagnostic Service Host
        'WdiSystemHost'     # Diagnostic System Host
        'PcaSvc'            # Program Compatibility Assistant Service

        # Network discovery
        'SSDPSRV'           # SSDP Discovery (UPnP/DLNA)
        'fdPHost'           # Function Discovery Provider Host
        'FDResPub'          # Function Discovery Resource Publication
        'lmhosts'           # TCP/IP NetBIOS Helper

        # Input & printing
        'TabletInputService'# Touch Keyboard and Handwriting Panel Service
        'Spooler'           # Print Spooler

        # Vendor-specific background services
        'LenovoSmartStandby'         # Lenovo Smart Standby
        'AMD Crash Defender Service' # AMD GPU crash telemetry/recovery
    )

    $perUserTemplates = @('OneSyncSvc', 'CDPUserSvc', 'WpnUserService')

    foreach ($svcName in $servicesToDisable) {
        $matchedServices = @(Get-Service -Name "$svcName*" -ErrorAction SilentlyContinue | Where-Object {
            $_.Name -eq $svcName -or $_.Name -like "$svcName`_*"
        })

        if ($matchedServices.Count -eq 0 -and -not ($perUserTemplates -contains $svcName)) {
            Write-Log "Service not found (skipping): $svcName" 'INFO'
            continue
        }

        foreach ($svc in $matchedServices) {
            if ($PSCmdlet.ShouldProcess($svc.Name, 'Stop and set StartupType to Disabled')) {
                try {
                    if ($svc.Status -eq 'Running') {
                        Stop-Service -Name $svc.Name -Force -ErrorAction Stop
                    }
                    Set-Service -Name $svc.Name -StartupType Disabled -ErrorAction Stop
                    Write-Log "Disabled service: $($svc.Name)" 'SUCCESS'
                }
                catch {
                    Write-Log "Set-Service failed for $($svc.Name) ($($_.Exception.Message)); attempting registry fallback..." 'WARN'
                    Set-RegistryValueSafe -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$($svc.Name)" -Name 'Start' -Value 4
                }
            }
        }

        # Ensure per-user service templates are also disabled so new session instances don't respawn
        if ($perUserTemplates -contains $svcName) {
            $templateRegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$svcName"
            if (Test-Path -Path $templateRegPath) {
                Set-RegistryValueSafe -Path $templateRegPath -Name 'Start' -Value 4
            }
        }
    }
}

function Invoke-DisableScheduledTasks {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Log '--- Disabling Telemetry Scheduled Tasks ---' 'INFO'

    $tasks = @(
        '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser'
        '\Microsoft\Windows\Application Experience\ProgramDataUpdater'
        '\Microsoft\Windows\Application Experience\StartupAppTask'
        '\Microsoft\Windows\Autochk\Proxy'
        '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator'
        '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip'
        '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector'
        '\Microsoft\Windows\Feedback\Siuf\DmClient'
        '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload'
        '\Microsoft\Windows\Maps\MapsToastTask'
        '\Microsoft\Windows\Maps\MapsUpdateTask'
    )

    foreach ($taskFullPath in $tasks) {
        $lastSlash = $taskFullPath.LastIndexOf('\')
        $taskPath = $taskFullPath.Substring(0, $lastSlash + 1)
        $taskName = $taskFullPath.Substring($lastSlash + 1)

        $task = Get-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction SilentlyContinue
        if (-not $task) {
            Write-Log "Scheduled task not found (skipping): $taskFullPath" 'INFO'
            continue
        }

        if ($PSCmdlet.ShouldProcess($taskFullPath, 'Disable Scheduled Task')) {
            try {
                Disable-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop | Out-Null
                Write-Log "Disabled scheduled task: $taskFullPath" 'SUCCESS'
            }
            catch {
                Write-Log "Failed to disable scheduled task $taskFullPath : $($_.Exception.Message)" 'WARN'
            }
        }
    }

    # Disable Microsoft Edge Update scheduled tasks
    $edgeUpdateTasks = @(Get-ScheduledTask -TaskName 'MicrosoftEdgeUpdateTaskMachine*' -ErrorAction SilentlyContinue)
    foreach ($edgeTask in $edgeUpdateTasks) {
        $fullName = "$($edgeTask.TaskPath)$($edgeTask.TaskName)"
        if ($PSCmdlet.ShouldProcess($fullName, 'Disable Scheduled Task')) {
            try {
                Disable-ScheduledTask -TaskPath $edgeTask.TaskPath -TaskName $edgeTask.TaskName -ErrorAction Stop | Out-Null
                Write-Log "Disabled scheduled task: $fullName" 'SUCCESS'
            }
            catch {
                Write-Log "Failed to disable scheduled task $fullName : $($_.Exception.Message)" 'WARN'
            }
        }
    }
}

function Invoke-ApplyUITweaks {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Log '--- Applying UI & Explorer Tweaks ---' 'INFO'

    # Show file extensions in Explorer
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'HideFileExt' -Value 0

    # Hide Cortana button, Task View button, People icon, and Meet Now on taskbar
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'ShowCortanaButton' -Value 0
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'ShowTaskViewButton' -Value 0
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced\People' -Name 'PeopleBand' -Value 0
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' -Name 'HideSCAMeetNow' -Value 1

    # Set Search box to icon only (1) instead of full search bar (2)
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Search' -Name 'SearchboxTaskbarMode' -Value 1

    # Disable News and Interests (Taskbar Feeds)
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds' -Name 'EnableFeeds' -Value 0
    Set-RegistryValueSafe -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Feeds' -Name 'ShellFeedsTaskbarViewMode' -Value 2

    # Disable Game DVR background recording
    Set-RegistryValueSafe -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_Enabled' -Value 0
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' -Name 'AllowGameDVR' -Value 0
}

function Invoke-DisableWindowsUpdate {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Log '--- Disabling Windows Update Services, Tasks & Policies ---' 'INFO'

    # Disable Windows Update & Delivery Optimization policies
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' -Name 'NoAutoUpdate' -Value 1
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' -Name 'AUOptions' -Value 1
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name 'DoNotConnectToWindowsUpdateInternetLocations' -Value 1
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name 'DisableWindowsUpdateAccess' -Value 1
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name 'ExcludeWUDriversInQualityUpdate' -Value 1
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' -Name 'DODownloadMode' -Value 0

    # Stop and disable Windows Update related services
    $wuServices = @(
        'wuauserv'      # Windows Update
        'UsoSvc'        # Update Orchestrator Service
        'BITS'          # Background Intelligent Transfer Service
        'DoSvc'         # Delivery Optimization
        'WaaSMedicSvc'  # Windows Update Medic Service
    )

    foreach ($svcName in $wuServices) {
        $svc = Get-Service -Name $svcName -ErrorAction SilentlyContinue
        if (-not $svc) {
            Write-Log "Service not found (skipping): $svcName" 'INFO'
            continue
        }

        if ($PSCmdlet.ShouldProcess($svcName, 'Stop and disable Windows Update service')) {
            try {
                if ($svc.Status -eq 'Running') {
                    Stop-Service -Name $svcName -Force -ErrorAction Stop
                }
                Set-Service -Name $svcName -StartupType Disabled -ErrorAction Stop
                Write-Log "Disabled Windows Update service: $svcName" 'SUCCESS'
            }
            catch {
                # Fallback via service registry key (needed for protected services like WaaSMedicSvc)
                Write-Log "Set-Service failed for $svcName ($($_.Exception.Message)); attempting registry fallback..." 'WARN'
                Set-RegistryValueSafe -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$svcName" -Name 'Start' -Value 4
            }
        }
    }

    # Disable Windows Update & UpdateOrchestrator scheduled tasks
    $wuTaskPaths = @(
        '\Microsoft\Windows\WindowsUpdate\'
        '\Microsoft\Windows\UpdateOrchestrator\'
    )

    foreach ($taskFolder in $wuTaskPaths) {
        $folderTasks = @(Get-ScheduledTask -TaskPath $taskFolder -ErrorAction SilentlyContinue)
        foreach ($task in $folderTasks) {
            $fullName = "$($task.TaskPath)$($task.TaskName)"
            if ($PSCmdlet.ShouldProcess($fullName, 'Disable Windows Update Scheduled Task')) {
                try {
                    Disable-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction Stop | Out-Null
                    Write-Log "Disabled scheduled task: $fullName" 'SUCCESS'
                }
                catch {
                    Write-Log "Failed to disable scheduled task $fullName : $($_.Exception.Message)" 'WARN'
                }
            }
        }
    }
}

function Invoke-RemoveOneDrive {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Log '--- Removing Microsoft OneDrive ---' 'INFO'

    $oneDriveSetup = $null
    $candidates = @(
        "$env:SystemRoot\SysWOW64\OneDriveSetup.exe",
        "$env:SystemRoot\System32\OneDriveSetup.exe"
    )
    foreach ($candidate in $candidates) {
        if (Test-Path -Path $candidate) {
            $oneDriveSetup = $candidate
            break
        }
    }

    if (-not $oneDriveSetup) {
        Write-Log 'OneDriveSetup.exe not found; OneDrive may already be removed.' 'INFO'
        return
    }

    if ($PSCmdlet.ShouldProcess('Microsoft OneDrive', 'Stop process and run uninstaller')) {
        try {
            Get-Process -Name 'OneDrive' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Process -FilePath $oneDriveSetup -ArgumentList '/uninstall' -Wait -NoNewWindow -ErrorAction Stop
            Write-Log 'OneDrive uninstalled successfully.' 'SUCCESS'
        }
        catch {
            Write-Log "Failed to uninstall OneDrive: $($_.Exception.Message)" 'WARN'
        }
    }

    # Prevent OneDrive from showing in File Explorer navigation pane
    Set-RegistryValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive' -Name 'DisableFileSyncNGSC' -Value 1
}
#endregion

#region Execution (Aggressive Mode)
$runWhatIf = $WhatIfPreference

if (-not $runWhatIf -and -not (Test-IsAdministrator)) {
    Write-Log 'Administrator privileges are required to apply system changes. Re-run PowerShell as Administrator, or use -WhatIf to preview.' 'ERROR'
    exit 1
}

Write-Log "Windows 10 Aggressive Debloater started. Log file: $LogPath" 'INFO'
if ($runWhatIf) {
    Write-Log 'Running in DRY RUN (-WhatIf) mode. No changes will be made.' 'WARN'
}

if (-not $runWhatIf) {
    New-SafetyRestorePoint -WhatIf:$runWhatIf
}

Invoke-RemoveBloatApps -WhatIf:$runWhatIf
Invoke-DisableTelemetry -WhatIf:$runWhatIf
Invoke-DisableCortanaAndWebSearch -WhatIf:$runWhatIf
Invoke-OptimizeServices -WhatIf:$runWhatIf
Invoke-DisableScheduledTasks -WhatIf:$runWhatIf
Invoke-ApplyUITweaks -WhatIf:$runWhatIf
Invoke-DisableWindowsUpdate -WhatIf:$runWhatIf
Invoke-RemoveOneDrive -WhatIf:$runWhatIf

Write-Log 'Windows 10 Aggressive Debloater finished! A system restart is recommended for all changes to take effect.' 'SUCCESS'
#endregion
