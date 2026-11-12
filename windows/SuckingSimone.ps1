#Requires -Version 5.1
<#
    Sucking Simone - een open, bloatware-vrij alternatief voor CCleaner
    -----------------------------------------------------------------
    * Geen account, geen licentie, geen telemetrie, geen advertenties
    * Geen achtergronddiensten, geen tray-icoon, geen automatische updates
    * Alles staat in dit ene script: lees zelf na wat het doet

    Functies:
      Overzicht (snelle controle), Opschonen, Register, Programma's verwijderen,
      Software-updates (winget), Stuurprogramma's, Opstarten, Contextmenu,
      Browser-extensies, Schijfanalyse, Dubbele bestanden, Systeemherstel,
      Schijf wissen, Opties (uitsluitingen, veilig verwijderen, ...)

    Instellingen, logboek en register-back-ups: %APPDATA%\SuckingSimone
#>

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName Microsoft.VisualBasic
Add-Type -AssemblyName System.Management

# =====================================================================
#  Beheerdersrechten / STA / 64-bit
# =====================================================================
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin  = (New-Object Security.Principal.WindowsPrincipal($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$isSta    = [Threading.Thread]::CurrentThread.GetApartmentState() -eq [Threading.ApartmentState]::STA
$needs64  = [Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess
if (-not $isAdmin -or -not $isSta -or $needs64) {
    $psExe = Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if ($needs64) { $psExe = Join-Path $env:windir 'Sysnative\WindowsPowerShell\v1.0\powershell.exe' }
    $argLine = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`""
    try {
        if ($isAdmin) { Start-Process -FilePath $psExe -ArgumentList $argLine }
        else { Start-Process -FilePath $psExe -ArgumentList $argLine -Verb RunAs }
    } catch {
        [void][Windows.Forms.MessageBox]::Show('Sucking Simone heeft beheerdersrechten nodig om systeembestanden en het register op te schonen.', 'Sucking Simone', 'OK', 'Warning')
    }
    exit
}

[Windows.Forms.Application]::EnableVisualStyles()

# =====================================================================
#  Paden, instellingen, logboek
# =====================================================================
$script:AppName      = 'Sucking Simone'
$script:AppVersion   = '1.0'
$script:AppDir       = Join-Path $env:APPDATA 'SuckingSimone'
$oldDir = Join-Path $env:APPDATA 'Schoonmaker'
if ((Test-Path -LiteralPath $oldDir) -and -not (Test-Path -LiteralPath $script:AppDir)) {
    try { Copy-Item -LiteralPath $oldDir -Destination $script:AppDir -Recurse -Force } catch { }   # oude instellingen meenemen
}
$script:Here         = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $PSCommandPath }
$script:IconFile     = Join-Path $script:Here 'SuckingSimone.ico'
$script:LogoFile     = Join-Path $script:Here 'SuckingSimone.png'
$script:BackupDir    = Join-Path $script:AppDir 'Back-ups'
$script:LogFile      = Join-Path $script:AppDir 'logboek.txt'
$script:SettingsFile = Join-Path $script:AppDir 'instellingen.json'
New-Item -ItemType Directory -Force -Path $script:BackupDir | Out-Null

$script:Opt = [ordered]@{
    AgeFilter             = $true    # Windows-tijdelijke bestanden alleen ouder dan 24 uur
    Secure                = $false   # bestanden overschrijven voor verwijderen
    RestorePointBeforeReg = $false   # herstelpunt maken voor registeropschoning
    AutoClose             = $false   # browsers/apps automatisch sluiten
    Exclusions            = @()      # mappen/bestanden die nooit worden opgeschoond
    Selected              = $null    # aangevinkte onderdelen (null = standaard)
}
if (Test-Path -LiteralPath $script:SettingsFile) {
    try {
        $j = Get-Content -LiteralPath $script:SettingsFile -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($p in $j.PSObject.Properties) { $script:Opt[$p.Name] = $p.Value }
    } catch { }
}
$script:Opt.Exclusions = @($script:Opt.Exclusions | Where-Object { $_ })
if ($null -ne $script:Opt.Selected) { $script:Opt.Selected = @($script:Opt.Selected) }

function Save-Settings {
    try {
        [pscustomobject]$script:Opt | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $script:SettingsFile -Encoding UTF8
    } catch { }
}

function Write-Log([string]$Text) {
    try { Add-Content -LiteralPath $script:LogFile -Value ("{0}  {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Text) -Encoding UTF8 } catch { }
}

# =====================================================================
#  Algemene hulpfuncties
# =====================================================================
function Format-Size([double]$Bytes) {
    if ($Bytes -lt 0)    { return '-' }
    if ($Bytes -ge 1TB)  { return ('{0:N2} TB' -f ($Bytes / 1TB)) }
    if ($Bytes -ge 1GB)  { return ('{0:N2} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB)  { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB)  { return ('{0:N0} KB' -f ($Bytes / 1KB)) }
    return ('{0:N0} B' -f $Bytes)
}

function Show-Info([string]$Text)  { [void][Windows.Forms.MessageBox]::Show($Text, $script:AppName, 'OK', 'Information') }
function Show-Warn([string]$Text)  { [void][Windows.Forms.MessageBox]::Show($Text, $script:AppName, 'OK', 'Warning') }
function Confirm-Action([string]$Text) {
    return ([Windows.Forms.MessageBox]::Show($Text, $script:AppName, 'YesNo', 'Question') -eq [Windows.Forms.DialogResult]::Yes)
}

function Set-Status([string]$Text) {
    if ($script:lblStatus) { $script:lblStatus.Text = $Text }
    [Windows.Forms.Application]::DoEvents()
}

function Set-Progress([int]$Value, [int]$Max) {
    if (-not $script:pbStatus) { return }
    if ($Max -le 0) { $script:pbStatus.Value = 0; $script:pbStatus.Visible = $false; return }
    $script:pbStatus.Visible = $true
    $script:pbStatus.Maximum = $Max
    $script:pbStatus.Value = [Math]::Min([Math]::Max($Value, 0), $Max)
}

function Test-Excluded([string]$Path) {
    foreach ($e in $script:Opt.Exclusions) {
        if ($e -and $Path.StartsWith([string]$e, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Open-InExplorer([string]$Path) {
    if (-not $Path) { return }
    if (Test-Path -LiteralPath $Path -PathType Leaf) { Start-Process explorer.exe "/select,`"$Path`"" }
    elseif (Test-Path -LiteralPath $Path) { Start-Process explorer.exe "`"$Path`"" }
}

function Open-RegeditAt([string]$Key) {
    try {
        $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Applets\Regedit'
        if (-not (Test-Path $k)) { New-Item -Path $k -Force | Out-Null }
        Set-ItemProperty -Path $k -Name LastKey -Value ("Computer\" + $Key)
        Start-Process regedit.exe '-m'
    } catch { }
}

function Remove-ToRecycleBin([string]$Path) {
    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($Path, 'OnlyErrorDialogs', 'SendToRecycleBin')
}

function Get-RegBase([string]$Hive) {
    switch ($Hive) {
        'HKEY_LOCAL_MACHINE' { return [Microsoft.Win32.Registry]::LocalMachine }
        'HKEY_CURRENT_USER'  { return [Microsoft.Win32.Registry]::CurrentUser }
        'HKEY_CLASSES_ROOT'  { return [Microsoft.Win32.Registry]::ClassesRoot }
        'HKEY_USERS'         { return [Microsoft.Win32.Registry]::Users }
    }
    return $null
}

function Open-RegKey([string]$Full, [bool]$Write = $false) {
    $parts = $Full -split '\\', 2
    $base = Get-RegBase $parts[0]
    if (-not $base) { return $null }
    if ($parts.Count -lt 2 -or -not $parts[1]) { return $base }
    try { return $base.OpenSubKey($parts[1], $Write) } catch { return $null }
}

function New-LVItem([object[]]$Cols) {
    $li = New-Object Windows.Forms.ListViewItem([string]$Cols[0])
    for ($i = 1; $i -lt $Cols.Count; $i++) { [void]$li.SubItems.Add([string]$Cols[$i]) }
    return $li
}

# Snelle recursieve bestandswandeling (slaat junctions/symlinks over)
$script:CancelWalk = $false
function Invoke-FileWalk([string]$Root, [scriptblock]$OnFile, [string]$Label = 'Scannen') {
    $script:CancelWalk = $false
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($Root)
    $n = 0
    while ($stack.Count -gt 0 -and -not $script:CancelWalk) {
        $d = $stack.Pop()
        $di = New-Object IO.DirectoryInfo($d)
        try {
            foreach ($f in $di.EnumerateFiles()) {
                & $OnFile $f
                $n++
                if (($n % 400) -eq 0) {
                    Set-Status ("{0}... {1:N0} bestanden ({2})" -f $Label, $n, $d)
                    if ($script:CancelWalk) { break }
                }
            }
        } catch { }
        try {
            foreach ($s in $di.EnumerateDirectories()) {
                if (-not ($s.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $stack.Push($s.FullName) }
            }
        } catch { }
    }
    return $n
}

# =====================================================================
#  OPSCHONEN - definitie van onderdelen
# =====================================================================
$script:CleanItems = New-Object System.Collections.ArrayList

function Test-AnyPathExists([string[]]$Paths) {
    foreach ($p in $Paths) {
        $x = [Environment]::ExpandEnvironmentVariables($p)
        if ($x.EndsWith('\*')) { $probe = $x.Substring(0, $x.Length - 2) } else { $probe = Split-Path -Path $x -Parent }
        if ($probe -and (Test-Path -Path $probe)) { return $true }
    }
    return $false
}

function Add-CleanItem {
    param(
        [string]$Cat, [string]$Name, [string[]]$Paths = @(), [bool]$Default = $true,
        [string[]]$Proc = @(), [bool]$Age = $false, [scriptblock]$Action = $null,
        [string]$Warn = $null, [string[]]$Services = @(), [bool]$Detect = $false
    )
    if ($Detect -and -not (Test-AnyPathExists $Paths)) { return }
    [void]$script:CleanItems.Add([pscustomobject]@{
        Key = "$Cat|$Name"; Cat = $Cat; Name = $Name; Paths = $Paths; Default = $Default; Proc = $Proc
        Age = $Age; Action = $Action; Warn = $Warn; Services = $Services
    })
}

function Join-Rel([string[]]$Roots, [string[]]$Rels) {
    $o = New-Object System.Collections.Generic.List[string]
    foreach ($r in $Roots) { foreach ($x in $Rels) { $o.Add("$r\$x") } }
    return , $o.ToArray()
}

# ---- Windows ----
$W = 'Windows'
Add-CleanItem $W 'Tijdelijke bestanden (gebruiker)' @('%TEMP%\*') -Age $true
Add-CleanItem $W 'Tijdelijke bestanden (Windows)'  @('%WINDIR%\Temp\*') -Age $true

$sid = $identity.User.Value
$rbPaths = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } |
    ForEach-Object { "$($_.RootDirectory.FullName)`$Recycle.Bin\$sid\`$*" })
Add-CleanItem $W 'Prullenbak legen' $rbPaths -Action { param($i) Clear-RecycleBin -Force -ErrorAction SilentlyContinue }

Add-CleanItem $W 'Miniatuur- en pictogramcache' @(
    '%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache_*.db',
    '%LOCALAPPDATA%\Microsoft\Windows\Explorer\iconcache_*.db')
Add-CleanItem $W 'Internetcache (INetCache)' @('%LOCALAPPDATA%\Microsoft\Windows\INetCache\*')
Add-CleanItem $W 'Windows-foutrapportage' @(
    '%PROGRAMDATA%\Microsoft\Windows\WER\ReportArchive\*',
    '%PROGRAMDATA%\Microsoft\Windows\WER\ReportQueue\*',
    '%PROGRAMDATA%\Microsoft\Windows\WER\Temp\*',
    '%LOCALAPPDATA%\Microsoft\Windows\WER\*')
Add-CleanItem $W 'Geheugendumps' @('%WINDIR%\MEMORY.DMP', '%WINDIR%\Minidump\*', '%LOCALAPPDATA%\CrashDumps\*')
Add-CleanItem $W 'DirectX/GPU-shadercache' @(
    '%LOCALAPPDATA%\D3DSCache\*', '%LOCALAPPDATA%\NVIDIA\DXCache\*', '%LOCALAPPDATA%\NVIDIA\GLCache\*',
    '%LOCALAPPDATA%\AMD\DxCache\*', '%LOCALAPPDATA%\AMD\GLCache\*', '%LOCALAPPDATA%\Intel\ShaderCache\*')
Add-CleanItem $W 'Windows-logbestanden' @(
    '%WINDIR%\Logs\CBS\*.log', '%WINDIR%\Logs\DISM\*.log', '%WINDIR%\Logs\MoSetup\*.log',
    '%WINDIR%\Panther\*.log', '%WINDIR%\*.log', '%WINDIR%\Debug\*.log') -Age $true
Add-CleanItem $W 'Windows Update-downloadcache' @('%WINDIR%\SoftwareDistribution\Download\*') -Default $false -Services @('wuauserv', 'bits')
Add-CleanItem $W 'Delivery Optimization-cache' @('%WINDIR%\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache\*') -Default $false -Action {
    param($i)
    if (Get-Command Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue) { Delete-DeliveryOptimizationCache -Force -ErrorAction SilentlyContinue }
    else { [void](Remove-ItemFiles $i) }
}
Add-CleanItem $W 'Prefetch-gegevens' @('%WINDIR%\Prefetch\*.pf') -Default $false -Warn 'Windows bouwt Prefetch opnieuw op; de eerste starts van programma''s kunnen daarna iets trager zijn.'
Add-CleanItem $W 'Recente documenten' @('%APPDATA%\Microsoft\Windows\Recent\*.lnk') -Default $false
Add-CleanItem $W 'Jumplists (taakbalk)' @('%APPDATA%\Microsoft\Windows\Recent\AutomaticDestinations\*', '%APPDATA%\Microsoft\Windows\Recent\CustomDestinations\*') -Default $false
Add-CleanItem $W 'DNS-cache' @() -Action { param($i) try { Clear-DnsClientCache -ErrorAction Stop } catch { & ipconfig.exe /flushdns | Out-Null } }
Add-CleanItem $W 'Klembord' @() -Default $false -Action { param($i) [Windows.Forms.Clipboard]::Clear() }
Add-CleanItem $W 'Windows-gebeurtenislogboeken' @() -Default $false -Warn 'Gebeurtenislogboeken zijn nuttig bij het oplossen van problemen. Weet je zeker dat je ze wilt wissen?' -Action {
    param($i)
    $sess = [System.Diagnostics.Eventing.Reader.EventLogSession]::GlobalSession
    foreach ($log in $sess.GetLogNames()) { try { $sess.ClearLog($log) } catch { } }
}

# ---- Browsers (Chromium) ----
$script:ChromiumBrowsers = @(
    @{ N = 'Google Chrome';  D = '%LOCALAPPDATA%\Google\Chrome\User Data';              P = 'chrome';  Single = $false },
    @{ N = 'Microsoft Edge'; D = '%LOCALAPPDATA%\Microsoft\Edge\User Data';             P = 'msedge';  Single = $false },
    @{ N = 'Brave';          D = '%LOCALAPPDATA%\BraveSoftware\Brave-Browser\User Data'; P = 'brave';   Single = $false },
    @{ N = 'Vivaldi';        D = '%LOCALAPPDATA%\Vivaldi\User Data';                    P = 'vivaldi'; Single = $false },
    @{ N = 'Opera';          D = '%APPDATA%\Opera Software\Opera Stable';                P = 'opera';   Single = $true },
    @{ N = 'Opera GX';       D = '%APPDATA%\Opera Software\Opera GX Stable';             P = 'opera';   Single = $true }
)
$msgCookies = 'Door cookies te verwijderen word je op (bijna) alle websites uitgelogd.'
$msgSession = 'Je open tabbladen worden bij de volgende start niet meer hersteld.'
foreach ($b in $script:ChromiumBrowsers) {
    if ($b.Single) { $roots = @($b.D, ($b.D -replace '%APPDATA%', '%LOCALAPPDATA%')) } else { $roots = @("$($b.D)\*") }
    if (-not (Test-Path -Path ([Environment]::ExpandEnvironmentVariables($b.D)))) { continue }
    Add-CleanItem $b.N 'Internetcache' (Join-Rel $roots @('Cache\*', 'Code Cache\*', 'GPUCache\*', 'Service Worker\CacheStorage\*', 'Service Worker\ScriptCache\*', 'DawnCache\*', 'DawnGraphiteCache\*', 'DawnWebGPUCache\*')) -Proc @($b.P)
    Add-CleanItem $b.N 'Geschiedenis en downloadlijst' (Join-Rel $roots @('History', 'History-journal', 'Visited Links', 'Top Sites', 'Top Sites-journal', 'Shortcuts', 'Shortcuts-journal')) -Default $false -Proc @($b.P)
    Add-CleanItem $b.N 'Cookies' (Join-Rel $roots @('Network\Cookies', 'Network\Cookies-journal', 'Cookies', 'Cookies-journal')) -Default $false -Proc @($b.P) -Warn $msgCookies
    Add-CleanItem $b.N 'Sessie (open tabbladen)' (Join-Rel $roots @('Sessions\*', 'Current Session', 'Current Tabs', 'Last Session', 'Last Tabs')) -Default $false -Proc @($b.P) -Warn $msgSession
}

# ---- Firefox ----
$ffRoots = @('%APPDATA%\Mozilla\Firefox\Profiles\*', '%LOCALAPPDATA%\Mozilla\Firefox\Profiles\*')
if (Test-Path -Path ([Environment]::ExpandEnvironmentVariables('%APPDATA%\Mozilla\Firefox\Profiles'))) {
    $F = 'Mozilla Firefox'
    Add-CleanItem $F 'Internetcache' (Join-Rel $ffRoots @('cache2\*', 'startupCache\*', 'thumbnails\*', 'jumpListCache\*', 'shader-cache\*')) -Proc @('firefox')
    Add-CleanItem $F 'Cookies' (Join-Rel $ffRoots @('cookies.sqlite', 'cookies.sqlite-wal', 'cookies.sqlite-shm')) -Default $false -Proc @('firefox') -Warn $msgCookies
    Add-CleanItem $F 'Formuliergeschiedenis' (Join-Rel $ffRoots @('formhistory.sqlite')) -Default $false -Proc @('firefox')
    Add-CleanItem $F 'Sessie (open tabbladen)' (Join-Rel $ffRoots @('sessionstore.jsonlz4', 'sessionstore-backups\*')) -Default $false -Proc @('firefox') -Warn $msgSession
}

# ---- Toepassingen (alleen als ze geinstalleerd zijn) ----
$A = 'Toepassingen'
Add-CleanItem $A 'Microsoft Teams (cache)' @(
    '%APPDATA%\Microsoft\Teams\Cache\*', '%APPDATA%\Microsoft\Teams\Code Cache\*', '%APPDATA%\Microsoft\Teams\GPUCache\*',
    '%LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\EBWebView\Default\Cache\*',
    '%LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\EBWebView\Default\Code Cache\*') -Proc @('ms-teams', 'Teams') -Detect $true
Add-CleanItem $A 'Discord (cache)' @('%APPDATA%\discord\Cache\*', '%APPDATA%\discord\Code Cache\*', '%APPDATA%\discord\GPUCache\*') -Proc @('Discord') -Detect $true
Add-CleanItem $A 'Spotify (cache)' @('%LOCALAPPDATA%\Spotify\Storage\*', '%LOCALAPPDATA%\Spotify\Data\*') -Proc @('Spotify') -Detect $true
Add-CleanItem $A 'Steam (webcache)' @('%LOCALAPPDATA%\Steam\htmlcache\*') -Proc @('steam', 'steamwebhelper') -Detect $true
Add-CleanItem $A 'Visual Studio Code (cache)' @('%APPDATA%\Code\Cache\*', '%APPDATA%\Code\CachedData\*', '%APPDATA%\Code\Code Cache\*', '%APPDATA%\Code\GPUCache\*') -Proc @('Code') -Detect $true
Add-CleanItem $A 'Microsoft Office (documentcache)' @('%LOCALAPPDATA%\Microsoft\Office\16.0\OfficeFileCache\*') -Default $false -Proc @('WINWORD', 'EXCEL', 'POWERPNT', 'OUTLOOK') -Detect $true
Add-CleanItem $A 'Java (cache)' @('%USERPROFILE%\AppData\LocalLow\Sun\Java\Deployment\cache\*') -Detect $true
Add-CleanItem $A 'NVIDIA (installatieresten)' @('%PROGRAMDATA%\NVIDIA Corporation\Downloader\*', '%PROGRAMDATA%\NVIDIA Corporation\NetService\*') -Detect $true

# =====================================================================
#  OPSCHONEN - engine
# =====================================================================
function Get-ItemFiles($Item) {
    $files = New-Object System.Collections.Generic.List[IO.FileInfo]
    $dirs  = New-Object System.Collections.Generic.List[string]
    $cut = $null
    if ($Item.Age -and $script:Opt.AgeFilter) { $cut = (Get-Date).AddHours(-24) }
    foreach ($p in $Item.Paths) {
        $x = [Environment]::ExpandEnvironmentVariables($p)
        $targets = @(Get-Item -Path $x -Force -ErrorAction SilentlyContinue)
        foreach ($t in $targets) {
            if ($null -eq $t) { continue }
            if (Test-Excluded $t.FullName) { continue }
            if ($t.PSIsContainer) {
                if ($t.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                $dirs.Add($t.FullName)
                foreach ($f in @(Get-ChildItem -LiteralPath $t.FullName -Recurse -Force -File -ErrorAction SilentlyContinue)) {
                    if ($cut -and $f.LastWriteTime -gt $cut) { continue }
                    if ($script:Opt.Exclusions.Count -gt 0 -and (Test-Excluded $f.FullName)) { continue }
                    $files.Add($f)
                }
            } elseif ($t -is [IO.FileInfo]) {
                if ($cut -and $t.LastWriteTime -gt $cut) { continue }
                $files.Add($t)
            }
        }
        [Windows.Forms.Application]::DoEvents()
    }
    $sum = 0L
    foreach ($f in $files) { $sum += $f.Length }
    return [pscustomobject]@{ Files = $files; Dirs = $dirs; Bytes = $sum }
}

function Invoke-SecureOverwrite([string]$Path, [long]$Length) {
    $fs = $null
    try {
        $fs = [IO.File]::Open($Path, 'Open', 'Write', 'None')
        $buf = New-Object byte[] 65536
        $left = $Length
        while ($left -gt 0) {
            $n = [int][Math]::Min([long]$left, [long]65536)
            $fs.Write($buf, 0, $n)
            $left -= $n
        }
        $fs.Flush()
    } catch { } finally { if ($fs) { $fs.Close() } }
}

function Remove-EmptyDirs([string]$Dir) {
    $sub = @(Get-ChildItem -LiteralPath $Dir -Recurse -Force -Directory -ErrorAction SilentlyContinue |
        Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } |
        Sort-Object { $_.FullName.Length } -Descending)
    foreach ($s in $sub) { try { [IO.Directory]::Delete($s.FullName, $false) } catch { } }
    try { [IO.Directory]::Delete($Dir, $false) } catch { }
}

function Remove-ItemFiles($Item) {
    $r = Get-ItemFiles $Item
    $bytes = 0L; $count = 0; $failed = 0
    foreach ($f in $r.Files) {
        try {
            if ($f.Attributes -band [IO.FileAttributes]::ReadOnly) { $f.Attributes = [IO.FileAttributes]::Normal }
            if ($script:Opt.Secure) { Invoke-SecureOverwrite $f.FullName $f.Length }
            [IO.File]::Delete($f.FullName)
            if (-not [IO.File]::Exists($f.FullName)) { $bytes += $f.Length; $count++ } else { $failed++ }
        } catch { $failed++ }
        if ((($count + $failed) % 300) -eq 0) { [Windows.Forms.Application]::DoEvents() }
    }
    foreach ($d in $r.Dirs) { Remove-EmptyDirs $d }
    return [pscustomobject]@{ Bytes = $bytes; Files = $count; Failed = $failed }
}

function Resolve-RunningApps($Items) {
    $procNames = @($Items | ForEach-Object { $_.Proc } | Where-Object { $_ } | Select-Object -Unique)
    if ($procNames.Count -eq 0) { return , @($Items) }
    $running = @(Get-Process -Name $procNames -ErrorAction SilentlyContinue)
    if ($running.Count -eq 0) { return , @($Items) }
    $names = (@($running | Select-Object -ExpandProperty ProcessName -Unique)) -join ', '
    if ($script:Opt.AutoClose) { $ans = [Windows.Forms.DialogResult]::Yes }
    else {
        $ans = [Windows.Forms.MessageBox]::Show(
            "De volgende programma's zijn nog geopend: $names`n`nJa = nu sluiten en daarna opschonen`nNee = deze onderdelen overslaan`nAnnuleren = stoppen",
            $script:AppName, 'YesNoCancel', 'Warning')
    }
    if ($ans -eq [Windows.Forms.DialogResult]::Cancel) { return $null }
    if ($ans -eq [Windows.Forms.DialogResult]::Yes) {
        $running | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 1500
        return , @($Items)
    }
    $runSet = @($running | ForEach-Object { $_.ProcessName })
    return , @($Items | Where-Object { -not (@($_.Proc | Where-Object { $runSet -contains $_ }).Count) })
}

function Get-CheckedCleanItems {
    $list = New-Object System.Collections.ArrayList
    foreach ($cn in $script:treeClean.Nodes) {
        foreach ($n in $cn.Nodes) { if ($n.Checked -and $n.Tag) { [void]$list.Add($n.Tag) } }
    }
    return $list
}

function Invoke-CleanRun([bool]$Analyze, [bool]$Quiet = $false) {
    $items = @(Get-CheckedCleanItems)
    if ($items.Count -eq 0) { if (-not $Quiet) { Show-Info 'Vink eerst een of meer onderdelen aan.' }; return 0L }
    if (-not $Analyze) {
        if (-not $Quiet -and -not (Confirm-Action ("Weet je zeker dat je {0} onderdelen wilt opschonen?`nVerwijderde bestanden komen niet in de prullenbak." -f $items.Count))) { return 0L }
        $items = Resolve-RunningApps $items
        if ($null -eq $items) { return 0L }
        $items = @($items)
    }
    $script:form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    $lv = $script:lvClean
    $lv.BeginUpdate(); $lv.Items.Clear(); $lv.EndUpdate()
    $totB = 0L; $totF = 0; $totFail = 0; $i = 0
    foreach ($it in $items) {
        $i++; Set-Progress $i $items.Count
        Set-Status ("{0}: {1} - {2}" -f ($(if ($Analyze) { 'Analyseren' } else { 'Opschonen' })), $it.Cat, $it.Name)
        $b = -1; $fc = '-'; $res = ''
        try {
            if ($Analyze) {
                if ($it.Paths.Count -gt 0) { $r = Get-ItemFiles $it; $b = $r.Bytes; $fc = $r.Files.Count }
                $res = 'Wordt opgeschoond'
            } else {
                foreach ($svc in $it.Services) { Stop-Service -Name $svc -Force -ErrorAction SilentlyContinue }
                if ($it.Action) {
                    $pre = $null
                    if ($it.Paths.Count -gt 0) { $pre = Get-ItemFiles $it }
                    & $it.Action $it
                    if ($pre) {
                        $post = Get-ItemFiles $it
                        $b = [Math]::Max([long]0, [long]($pre.Bytes - $post.Bytes)); $fc = [Math]::Max(0, $pre.Files.Count - $post.Files.Count)
                    }
                    $res = 'Uitgevoerd'
                } else {
                    $r = Remove-ItemFiles $it
                    $b = $r.Bytes; $fc = $r.Files; $totFail += $r.Failed
                    if ($r.Failed -gt 0) { $res = "$($r.Failed) overgeslagen (in gebruik)" } else { $res = 'Opgeschoond' }
                }
                foreach ($svc in $it.Services) { Start-Service -Name $svc -ErrorAction SilentlyContinue }
            }
        } catch { $res = 'Fout: ' + $_.Exception.Message }
        if ($b -gt 0) { $totB += $b }
        if ($fc -is [int] -or $fc -is [long]) { $totF += $fc }
        $li = New-LVItem @("$($it.Cat) - $($it.Name)", $fc, (Format-Size $b), $res)
        $li.Tag = $b
        [void]$lv.Items.Add($li)
    }
    Set-Progress 0 0
    $script:form.Cursor = [Windows.Forms.Cursors]::Default
    if ($Analyze) {
        $msg = "Analyse voltooid: {0} kan worden vrijgemaakt ({1:N0} bestanden)." -f (Format-Size $totB), $totF
    } else {
        $msg = "Opschonen voltooid: {0} vrijgemaakt ({1:N0} bestanden verwijderd" -f (Format-Size $totB), $totF
        if ($totFail -gt 0) { $msg += ", $totFail in gebruik en overgeslagen" }
        $msg += ')'
        Write-Log $msg
    }
    $script:lblCleanSum.Text = $msg
    Set-Status $msg
    return $totB
}

# =====================================================================
#  REGISTER
# =====================================================================
$script:RegIssues = New-Object System.Collections.ArrayList

function Get-ExeFromCommand([string]$Cmd) {
    if ([string]::IsNullOrWhiteSpace($Cmd)) { return $null }
    $c = [Environment]::ExpandEnvironmentVariables($Cmd.Trim())
    if ($c.StartsWith('"')) {
        $end = $c.IndexOf('"', 1)
        if ($end -gt 1) { return $c.Substring(1, $end - 1) } else { return $null }
    }
    $m = [regex]::Match($c, '^(.+?\.(exe|com|bat|cmd|dll|scr|cpl|msc|vbs|js|ps1|lnk))(\s|,|$)', 'IgnoreCase')
    if ($m.Success) { return $m.Groups[1].Value }
    return ($c -split '\s+')[0]
}

function Test-FileExists([string]$P) {
    if ([string]::IsNullOrWhiteSpace($P)) { return $true }
    $P = [Environment]::ExpandEnvironmentVariables($P.Trim().Trim('"'))
    if ($P -match '^\\\\') { return $true }                          # netwerkpad: niet controleren
    if ($P -notmatch '^[A-Za-z]:\\') {
        if ($P.Contains('\')) { return $true }                         # relatief pad: onbekend, niet melden
        try {
            if (Test-Path -LiteralPath (Join-Path $env:windir "System32\$P")) { return $true }
            if (Test-Path -LiteralPath (Join-Path $env:windir $P)) { return $true }
            return [bool](Get-Command -Name $P -CommandType Application -ErrorAction SilentlyContinue)
        } catch { return $true }
    }
    try {
        if (Test-Path -LiteralPath $P) { return $true }
        if ($P -match '\\System32\\') {
            $alt = $P -replace '\\System32\\', '\SysWOW64\'
            if (Test-Path -LiteralPath $alt) { return $true }
        }
        return $false
    } catch { return $true }
}

function Add-RegIssue($Cat, $Problem, $Key, $Value, $Data) {
    [void]$script:RegIssues.Add([pscustomobject]@{ Cat = $Cat; Problem = $Problem; Key = $Key; Value = $Value; Data = $Data })
}

function Find-RegSharedDlls {
    foreach ($kp in @('HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\SharedDLLs', 'HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\SharedDLLs')) {
        $k = Open-RegKey $kp; if (-not $k) { continue }
        foreach ($n in $k.GetValueNames()) {
            if ($n -and -not (Test-FileExists $n)) { Add-RegIssue "Gedeelde DLL's" 'Ontbrekend gedeeld bestand' $kp $n $n }
        }
        $k.Close()
    }
}

function Find-RegAppPaths {
    foreach ($kp in @('HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths', 'HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths', 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\App Paths')) {
        $k = Open-RegKey $kp; if (-not $k) { continue }
        foreach ($n in $k.GetSubKeyNames()) {
            try {
                $sk = $k.OpenSubKey($n); if (-not $sk) { continue }
                $v = [string]$sk.GetValue(''); $sk.Close()
                $exe = Get-ExeFromCommand $v
                if ($exe -and -not (Test-FileExists $exe)) { Add-RegIssue 'Toepassingspaden' 'Programma bestaat niet meer' "$kp\$n" $null $exe }
            } catch { }
        }
        $k.Close()
    }
}

$script:UninstallRoots = @(
    'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Uninstall')

function Find-RegUninstall {
    foreach ($kp in $script:UninstallRoots) {
        $k = Open-RegKey $kp; if (-not $k) { continue }
        foreach ($n in $k.GetSubKeyNames()) {
            try {
                $sk = $k.OpenSubKey($n); if (-not $sk) { continue }
                $dn = [string]$sk.GetValue('DisplayName'); $us = [string]$sk.GetValue('UninstallString'); $sk.Close()
                if (-not $dn -or -not $us -or $us -match 'msiexec') { continue }
                $exe = Get-ExeFromCommand $us
                if ($exe -and -not (Test-FileExists $exe)) { Add-RegIssue 'Programma-installaties' "Verwijderprogramma ontbreekt: $dn" "$kp\$n" $null $exe }
            } catch { }
        }
        $k.Close()
    }
}

$script:RunSources = @(
    @{ Key = 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run';              Approved = 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';   Label = 'Register (gebruiker)' },
    @{ Key = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Run';             Approved = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';  Label = 'Register (alle gebruikers)' },
    @{ Key = 'HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'; Label = 'Register (32-bit)' }
)
$script:FolderSources = @(
    @{ Path = (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup');     Approved = 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder';  Label = 'Opstartmap (gebruiker)' },
    @{ Path = (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\StartUp'); Approved = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Label = 'Opstartmap (alle gebruikers)' }
)

function Find-RegRun {
    foreach ($s in $script:RunSources) {
        $k = Open-RegKey $s.Key; if (-not $k) { continue }
        foreach ($n in $k.GetValueNames()) {
            if (-not $n) { continue }
            $exe = Get-ExeFromCommand ([string]$k.GetValue($n))
            if ($exe -and -not (Test-FileExists $exe)) { Add-RegIssue 'Opstartvermeldingen' "Opstartprogramma bestaat niet meer: $n" $s.Key $n $exe }
        }
        $k.Close()
    }
}

function Find-RegMuiCache {
    $kp = 'HKEY_CURRENT_USER\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache'
    $k = Open-RegKey $kp; if (-not $k) { return }
    foreach ($n in $k.GetValueNames()) {
        $m = [regex]::Match($n, '^([A-Za-z]:\\.+?\.exe)\.(FriendlyAppName|ApplicationCompany)$', 'IgnoreCase')
        if ($m.Success -and -not (Test-FileExists $m.Groups[1].Value)) { Add-RegIssue 'MUI-cache' 'Verwijst naar ontbrekend programma' $kp $n $m.Groups[1].Value }
    }
    $k.Close()
}

function Find-RegInstallerFolders {
    $kp = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\Folders'
    $k = Open-RegKey $kp; if (-not $k) { return }
    foreach ($n in $k.GetValueNames()) {
        if ($n -match '^[A-Za-z]:\\') {
            try { if (-not (Test-Path -LiteralPath $n)) { Add-RegIssue 'Installer-mappen' 'Map bestaat niet meer' $kp $n $n } } catch { }
        }
    }
    $k.Close()
}

function Find-RegFonts {
    foreach ($kp in @('HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts', 'HKEY_CURRENT_USER\Software\Microsoft\Windows NT\CurrentVersion\Fonts')) {
        $k = Open-RegKey $kp; if (-not $k) { continue }
        foreach ($n in $k.GetValueNames()) {
            $d = [string]$k.GetValue($n); if (-not $d) { continue }
            $d = [Environment]::ExpandEnvironmentVariables($d)
            try {
                if ($d -match '^[A-Za-z]:\\') { $ok = Test-Path -LiteralPath $d }
                else { $ok = (Test-Path -LiteralPath (Join-Path $env:windir "Fonts\$d")) -or (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Fonts\$d")) }
                if (-not $ok) { Add-RegIssue 'Lettertypen' "Lettertypebestand ontbreekt: $n" $kp $n $d }
            } catch { }
        }
        $k.Close()
    }
}

function Find-RegServices {
    $kp = 'HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services'
    $k = Open-RegKey $kp; if (-not $k) { return }
    foreach ($n in $k.GetSubKeyNames()) {
        try {
            $sk = $k.OpenSubKey($n); if (-not $sk) { continue }
            $type = $sk.GetValue('Type'); $img = [string]$sk.GetValue('ImagePath', $null, 'DoNotExpandEnvironmentNames'); $sk.Close()
            if (-not $img -or -not ($type -eq 16 -or $type -eq 32)) { continue }
            $p = $img -replace '^\\SystemRoot\\', ($env:windir + '\') -replace '^\\\?\?\\', '' -replace '^(?i)system32\\', ($env:windir + '\System32\')
            $exe = Get-ExeFromCommand $p
            if ($exe -and -not (Test-FileExists $exe)) { Add-RegIssue 'Windows-services' "Service-bestand ontbreekt: $n" "$kp\$n" $null $exe }
        } catch { }
    }
    $k.Close()
}

$script:RegChecks = [ordered]@{
    "Gedeelde DLL's (SharedDLLs)"            = @{ Fn = 'Find-RegSharedDlls';       Default = $true }
    'Toepassingspaden (App Paths)'           = @{ Fn = 'Find-RegAppPaths';         Default = $true }
    'Programma-installaties (Uninstall)'     = @{ Fn = 'Find-RegUninstall';        Default = $true }
    'Opstartvermeldingen (Run)'              = @{ Fn = 'Find-RegRun';              Default = $true }
    'MUI-cache'                              = @{ Fn = 'Find-RegMuiCache';         Default = $true }
    'Installer-mappen'                       = @{ Fn = 'Find-RegInstallerFolders'; Default = $true }
    'Lettertypen'                            = @{ Fn = 'Find-RegFonts';            Default = $true }
    'Windows-services (geavanceerd)'         = @{ Fn = 'Find-RegServices';         Default = $false }
}

function Backup-RegKeys([string[]]$Keys) {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backup = Join-Path $script:BackupDir "register-$stamp.reg"
    $sb = New-Object Text.StringBuilder
    [void]$sb.AppendLine('Windows Registry Editor Version 5.00')
    foreach ($k in $Keys) {
        $tmp = [IO.Path]::GetTempFileName()
        & reg.exe export "$k" "$tmp" /y 2>&1 | Out-Null
        if ((Test-Path -LiteralPath $tmp) -and (Get-Item -LiteralPath $tmp).Length -gt 0) {
            $lines = Get-Content -LiteralPath $tmp -Encoding Unicode | Select-Object -Skip 1
            foreach ($l in $lines) { [void]$sb.AppendLine($l) }
        }
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
    [IO.File]::WriteAllText($backup, $sb.ToString(), [Text.Encoding]::Unicode)
    return $backup
}

function Repair-RegIssues($Issues) {
    $keys = @($Issues | ForEach-Object { $_.Key } | Select-Object -Unique)
    Set-Status 'Back-up van het register maken...'
    $backup = Backup-RegKeys $keys
    $ok = 0; $fail = 0
    foreach ($is in $Issues) {
        try {
            if ($is.Cat -eq 'Windows-services') {
                $svc = $is.Key.Substring($is.Key.LastIndexOf('\') + 1)
                & sc.exe delete "$svc" | Out-Null
                if ($LASTEXITCODE -eq 0) { $ok++ } else { $fail++ }
                continue
            }
            if ($null -ne $is.Value) {
                $k = Open-RegKey $is.Key $true
                if ($k) { $k.DeleteValue([string]$is.Value, $false); $k.Close(); $ok++ } else { $fail++ }
            } else {
                $idx = $is.Key.LastIndexOf('\')
                $pk = Open-RegKey $is.Key.Substring(0, $idx) $true
                if ($pk) { $pk.DeleteSubKeyTree($is.Key.Substring($idx + 1), $false); $pk.Close(); $ok++ } else { $fail++ }
            }
        } catch { $fail++ }
    }
    Write-Log "Register: $ok problemen opgelost, $fail mislukt. Back-up: $backup"
    return [pscustomobject]@{ Ok = $ok; Fail = $fail; Backup = $backup }
}

# =====================================================================
#  SYSTEEMHERSTEL
# =====================================================================
function New-RestorePointSafe([string]$Desc) {
    $rk = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $prev = $null
    try { $prev = (Get-ItemProperty -Path $rk -Name SystemRestorePointCreationFrequency -ErrorAction Stop).SystemRestorePointCreationFrequency } catch { }
    try { New-ItemProperty -Path $rk -Name SystemRestorePointCreationFrequency -Value 0 -PropertyType DWord -Force | Out-Null } catch { }
    $ok = $false; $err = ''
    try {
        Set-Status 'Herstelpunt maken (dit kan even duren)...'
        Checkpoint-Computer -Description $Desc -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
        $ok = $true
    } catch { $err = $_.Exception.Message }
    try {
        if ($null -ne $prev) { Set-ItemProperty -Path $rk -Name SystemRestorePointCreationFrequency -Value $prev }
        else { Remove-ItemProperty -Path $rk -Name SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue }
    } catch { }
    if (-not $ok) { Show-Warn "Kon geen herstelpunt maken:`n$err`n`nControleer of Systeembescherming aan staat voor het systeemstation." }
    else { Write-Log "Herstelpunt gemaakt: $Desc" }
    Set-Status 'Gereed'
    return $ok
}

function Get-RestorePointList {
    $list = New-Object System.Collections.ArrayList
    try { $rps = @(Get-ComputerRestorePoint -ErrorAction Stop) } catch { return , $list }
    $types = @{ 0 = 'Programma-installatie'; 1 = 'Programma verwijderd'; 7 = 'Systeemcontrolepunt'; 10 = 'Stuurprogramma'; 12 = 'Instellingen gewijzigd'; 13 = 'Geannuleerd' }
    foreach ($r in $rps) {
        $dt = [Management.ManagementDateTimeConverter]::ToDateTime($r.CreationTime)
        $t = $types[[int]$r.RestorePointType]; if (-not $t) { $t = [string]$r.RestorePointType }
        [void]$list.Add([pscustomobject]@{ Seq = [int]$r.SequenceNumber; Time = $dt; Desc = $r.Description; Type = $t })
    }
    return , $list
}

# =====================================================================
#  PROGRAMMA'S
# =====================================================================
function Get-InstalledPrograms([bool]$IncludeStore) {
    $list = New-Object System.Collections.ArrayList
    $seen = @{}
    foreach ($root in $script:UninstallRoots) {
        $rk = Open-RegKey $root; if (-not $rk) { continue }
        foreach ($n in $rk.GetSubKeyNames()) {
            try {
                $sk = $rk.OpenSubKey($n); if (-not $sk) { continue }
                $dn = [string]$sk.GetValue('DisplayName')
                $skip = (-not $dn) -or ($sk.GetValue('SystemComponent') -eq 1) -or $sk.GetValue('ParentKeyName') -or ([string]$sk.GetValue('ReleaseType') -match 'Update|Hotfix')
                if (-not $skip) {
                    $ver = [string]$sk.GetValue('DisplayVersion')
                    $dedupe = "$dn|$ver"
                    if (-not $seen.ContainsKey($dedupe)) {
                        $seen[$dedupe] = 1
                        $size = $sk.GetValue('EstimatedSize'); if ($size) { $size = [long]$size * 1KB } else { $size = -1 }
                        $date = [string]$sk.GetValue('InstallDate')
                        if ($date -match '^(\d{4})(\d{2})(\d{2})$') { $date = "$($Matches[3])-$($Matches[2])-$($Matches[1])" }
                        [void]$list.Add([pscustomobject]@{
                            Type = 'Bureaublad'; Name = $dn; Publisher = [string]$sk.GetValue('Publisher'); Version = $ver
                            Size = $size; Date = $date; Uninstall = [string]$sk.GetValue('UninstallString')
                            Modify = [string]$sk.GetValue('ModifyPath'); Key = "$root\$n"; Package = $null
                            Location = [string]$sk.GetValue('InstallLocation')
                        })
                    }
                }
                $sk.Close()
            } catch { }
        }
        $rk.Close()
    }
    if ($IncludeStore) {
        try {
            foreach ($p in @(Get-AppxPackage -PackageTypeFilter Main -ErrorAction Stop | Where-Object { -not $_.NonRemovable -and $_.SignatureKind -ne 'System' })) {
                [void]$list.Add([pscustomobject]@{
                    Type = 'Store-app'; Name = $p.Name; Publisher = ($p.Publisher -replace '^CN=([^,]+).*', '$1'); Version = [string]$p.Version
                    Size = -1; Date = ''; Uninstall = $null; Modify = $null; Key = $null; Package = $p.PackageFullName; Location = $p.InstallLocation
                })
            }
        } catch { }
    }
    return , @($list | Sort-Object Name)
}

# =====================================================================
#  SOFTWARE-UPDATES (winget)
# =====================================================================
function Get-WingetPath {
    $c = Get-Command winget.exe -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $p = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path -LiteralPath $p) { return $p }
    return $null
}

function Get-Column([string]$Line, [int[]]$Starts, [int]$K) {
    $a = $Starts[$K]
    if ($a -ge $Line.Length) { return '' }
    if ($K + 1 -lt $Starts.Count) { $b = [Math]::Min($Starts[$K + 1], $Line.Length) } else { $b = $Line.Length }
    return $Line.Substring($a, $b - $a).Trim()
}

function Get-WingetUpgrades {
    $wg = Get-WingetPath
    if (-not $wg) { return $null }
    $prev = $null
    try { $prev = [Console]::OutputEncoding; [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
    try { $raw = @(& $wg upgrade --include-unknown --accept-source-agreements --disable-interactivity 2>$null) }
    finally { if ($prev) { try { [Console]::OutputEncoding = $prev } catch { } } }
    $lines = @($raw | ForEach-Object { $s = [string]$_; $ix = $s.LastIndexOf("`r"); if ($ix -ge 0) { $s = $s.Substring($ix + 1) }; $s })
    $res = New-Object System.Collections.ArrayList
    for ($i = 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -notmatch '^\s*-{10,}\s*$') { continue }
        $hdr = $lines[$i - 1]
        $starts = @([regex]::Matches($hdr, '\S+') | ForEach-Object { $_.Index })
        if ($starts.Count -lt 4) { continue }
        for ($j = $i + 1; $j -lt $lines.Count; $j++) {
            $l = $lines[$j]
            if ($l.Length -lt $starts[3] -or $l -match '^\s*-{10,}') { break }
            $id = Get-Column $l $starts 1
            $avail = Get-Column $l $starts 3
            if (-not $id -or $id -match '\s' -or -not $avail) { continue }
            $src = ''; if ($starts.Count -ge 5) { $src = Get-Column $l $starts 4 }
            [void]$res.Add([pscustomobject]@{ Name = (Get-Column $l $starts 0); Id = $id; Version = (Get-Column $l $starts 2); Available = $avail; Source = $src })
        }
    }
    return , $res
}

function Start-EncodedPowerShell([string]$Command, [bool]$Wait = $true) {
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Command))
    $p = Start-Process -FilePath powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $enc" -PassThru
    if ($Wait) {
        while (-not $p.HasExited) { Start-Sleep -Milliseconds 300; [Windows.Forms.Application]::DoEvents() }
    }
}

# =====================================================================
#  OPSTARTEN / CONTEXTMENU
# =====================================================================
$script:Wsh = New-Object -ComObject WScript.Shell

function Get-ApprovedState([string]$ApprovedKey, [string]$Name) {
    $k = Open-RegKey $ApprovedKey; if (-not $k) { return $true }
    $v = $k.GetValue($Name); $k.Close()
    if ($v -is [byte[]] -and $v.Length -gt 0) { return (($v[0] -band 1) -eq 0) }
    return $true
}

function Set-ApprovedState([string]$ApprovedKey, [string]$Name, [bool]$Enabled) {
    $parts = $ApprovedKey -split '\\', 2
    $k = (Get-RegBase $parts[0]).CreateSubKey($parts[1])
    $b = New-Object byte[] 12
    if ($Enabled) { $b[0] = 2 } else { $b[0] = 3; [BitConverter]::GetBytes((Get-Date).ToFileTime()).CopyTo($b, 4) }
    $k.SetValue($Name, $b, [Microsoft.Win32.RegistryValueKind]::Binary)
    $k.Close()
}

function Get-StartupEntries {
    $list = New-Object System.Collections.ArrayList
    foreach ($s in $script:RunSources) {
        $k = Open-RegKey $s.Key; if (-not $k) { continue }
        foreach ($n in $k.GetValueNames()) {
            if (-not $n) { continue }
            [void]$list.Add([pscustomobject]@{ Kind = 'Run'; Name = $n; Command = [string]$k.GetValue($n); Location = $s.Label
                Enabled = (Get-ApprovedState $s.Approved $n); Approved = $s.Approved; ApprovedName = $n; Key = $s.Key; Path = $null; TaskName = $null; TaskPath = $null })
        }
        $k.Close()
    }
    foreach ($s in $script:FolderSources) {
        if (-not (Test-Path -LiteralPath $s.Path)) { continue }
        foreach ($f in @(Get-ChildItem -LiteralPath $s.Path -File -Force -ErrorAction SilentlyContinue)) {
            if ($f.Name -eq 'desktop.ini') { continue }
            $target = $f.FullName
            if ($f.Extension -eq '.lnk') { try { $sc = $script:Wsh.CreateShortcut($f.FullName); $target = ($sc.TargetPath + ' ' + $sc.Arguments).Trim() } catch { } }
            [void]$list.Add([pscustomobject]@{ Kind = 'Folder'; Name = $f.BaseName; Command = $target; Location = $s.Label
                Enabled = (Get-ApprovedState $s.Approved $f.Name); Approved = $s.Approved; ApprovedName = $f.Name; Key = $null; Path = $f.FullName; TaskName = $null; TaskPath = $null })
        }
    }
    try {
        foreach ($t in @(Get-ScheduledTask -ErrorAction Stop | Where-Object { $_.TaskPath -notlike '\Microsoft\*' })) {
            $cmd = (@($t.Actions) | ForEach-Object { ([string]$_.Execute + ' ' + [string]$_.Arguments).Trim() }) -join ' ; '
            [void]$list.Add([pscustomobject]@{ Kind = 'Task'; Name = $t.TaskName; Command = $cmd; Location = "Taakplanner $($t.TaskPath)"
                Enabled = ([string]$t.State -ne 'Disabled'); Approved = $null; ApprovedName = $null; Key = $null; Path = $null; TaskName = $t.TaskName; TaskPath = $t.TaskPath })
        }
    } catch { }
    return $list
}

$script:ContextRoots = @(
    @{ K = '*\shellex\ContextMenuHandlers';                    L = 'Bestanden' },
    @{ K = 'AllFilesystemObjects\shellex\ContextMenuHandlers'; L = 'Bestanden en mappen' },
    @{ K = 'Directory\shellex\ContextMenuHandlers';            L = 'Mappen' },
    @{ K = 'Directory\Background\shellex\ContextMenuHandlers'; L = 'Mapachtergrond' },
    @{ K = 'Folder\shellex\ContextMenuHandlers';               L = 'Map (Folder)' },
    @{ K = 'Drive\shellex\ContextMenuHandlers';                L = 'Stations' }
)

function Get-ContextMenuEntries {
    $list = New-Object System.Collections.ArrayList
    $cr = [Microsoft.Win32.Registry]::ClassesRoot
    foreach ($r in $script:ContextRoots) {
        $rk = $null; try { $rk = $cr.OpenSubKey($r.K) } catch { }
        if (-not $rk) { continue }
        foreach ($n in $rk.GetSubKeyNames()) {
            try {
                $sk = $rk.OpenSubKey($n); if (-not $sk) { continue }
                $def = [string]$sk.GetValue(''); $sk.Close()
                $clsid = ''
                $m = [regex]::Match($def, '\{[0-9A-Fa-f\-]{36}\}')
                if ($m.Success) { $clsid = $m.Value } elseif ($n -match '^\{[0-9A-Fa-f\-]{36}\}$') { $clsid = $n }
                $desc = ''; $file = ''
                if ($clsid) {
                    $ck = $cr.OpenSubKey("CLSID\$clsid")
                    if ($ck) {
                        $desc = [string]$ck.GetValue('')
                        $ik = $ck.OpenSubKey('InprocServer32'); if ($ik) { $file = [string]$ik.GetValue(''); $ik.Close() }
                        $ck.Close()
                    }
                }
                [void]$list.Add([pscustomobject]@{ Name = $n; Where = $r.L; Desc = $desc; File = $file; Enabled = (-not $def.StartsWith('-'))
                    Toggleable = [bool]$m.Success; Key = "$($r.K)\$n"; Default = $def })
            } catch { }
        }
        $rk.Close()
    }
    return $list
}

# =====================================================================
#  BROWSER-EXTENSIES
# =====================================================================
function Resolve-ExtName([string]$VerDir, $Manifest) {
    $name = [string]$Manifest.name
    $m = [regex]::Match($name, '^__MSG_(.+)__$')
    if ($m.Success) {
        $key = $m.Groups[1].Value
        $loc = 'en'; if ($Manifest.default_locale) { $loc = [string]$Manifest.default_locale }
        foreach ($l in @('nl', $loc, 'en', 'en_US')) {
            $mf = Join-Path $VerDir "_locales\$l\messages.json"
            if (Test-Path -LiteralPath $mf) {
                try {
                    $j = Get-Content -LiteralPath $mf -Raw -Encoding UTF8 | ConvertFrom-Json
                    $p = $j.PSObject.Properties | Where-Object { $_.Name -eq $key } | Select-Object -First 1
                    if ($p -and $p.Value.message) { return [string]$p.Value.message }
                } catch { }
            }
        }
    }
    return $name
}

function Get-BrowserExtensions {
    $list = New-Object System.Collections.ArrayList
    foreach ($b in $script:ChromiumBrowsers) {
        $base = [Environment]::ExpandEnvironmentVariables($b.D)
        if (-not (Test-Path -LiteralPath $base)) { continue }
        if ($b.Single) { $profiles = @(Get-Item -LiteralPath $base) }
        else { $profiles = @(Get-ChildItem -LiteralPath $base -Directory -ErrorAction SilentlyContinue | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'Extensions') }) }
        foreach ($pr in $profiles) {
            $extRoot = Join-Path $pr.FullName 'Extensions'
            foreach ($ext in @(Get-ChildItem -LiteralPath $extRoot -Directory -ErrorAction SilentlyContinue)) {
                $ver = Get-ChildItem -LiteralPath $ext.FullName -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
                if (-not $ver) { continue }
                $mfPath = Join-Path $ver.FullName 'manifest.json'
                if (-not (Test-Path -LiteralPath $mfPath)) { continue }
                try {
                    $mf = Get-Content -LiteralPath $mfPath -Raw -Encoding UTF8 | ConvertFrom-Json
                    [void]$list.Add([pscustomobject]@{ Browser = $b.N; Profile = $pr.Name; Name = (Resolve-ExtName $ver.FullName $mf); Version = [string]$mf.version
                        Id = $ext.Name; Path = $ext.FullName; ProfileDir = $pr.FullName; Proc = $b.P; Kind = 'Chromium' })
                } catch { }
            }
        }
    }
    $ffBase = Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles'
    foreach ($pr in @(Get-ChildItem -LiteralPath $ffBase -Directory -ErrorAction SilentlyContinue)) {
        $ej = Join-Path $pr.FullName 'extensions.json'
        if (-not (Test-Path -LiteralPath $ej)) { continue }
        try {
            $j = Get-Content -LiteralPath $ej -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($a in @($j.addons)) {
                if ($a.type -ne 'extension' -or $a.location -ne 'app-profile') { continue }
                $nm = [string]$a.defaultLocale.name; if (-not $nm) { $nm = [string]$a.id }
                [void]$list.Add([pscustomobject]@{ Browser = 'Mozilla Firefox'; Profile = $pr.Name; Name = $nm; Version = [string]$a.version
                    Id = [string]$a.id; Path = [string]$a.path; ProfileDir = $pr.FullName; Proc = 'firefox'; Kind = 'Firefox' })
            }
        } catch { }
    }
    return $list
}

# =====================================================================
#  SCHIJFANALYSE - categorieen
# =====================================================================
$script:ExtCat = @{}
$catDefs = [ordered]@{
    'Afbeeldingen'  = 'jpg jpeg png gif bmp tif tiff webp heic heif raw cr2 cr3 nef arw dng psd svg ico'
    'Muziek'        = 'mp3 wav flac aac ogg wma m4a opus aiff mid'
    'Video'         = 'mp4 mkv avi mov wmv flv webm m4v mpg mpeg ts 3gp vob'
    'Documenten'    = 'pdf doc docx xls xlsx ppt pptx txt rtf odt ods odp csv md epub one'
    'Archieven'     = 'zip rar 7z tar gz tgz bz2 xz iso cab img vhd vhdx'
    'E-mail'        = 'pst ost eml msg mbox'
    "Programma's"   = 'exe dll msi msix appx sys'
}
foreach ($c in $catDefs.Keys) { foreach ($e in ($catDefs[$c] -split ' ')) { $script:ExtCat[".$e"] = $c } }

# =====================================================================
#  USER INTERFACE
# =====================================================================
$script:FontUI    = New-Object Drawing.Font('Segoe UI', 9)
$script:FontBig   = New-Object Drawing.Font('Segoe UI Semibold', 16)
$script:FontMid   = New-Object Drawing.Font('Segoe UI', 11)
$script:FontTitle = New-Object Drawing.Font('Segoe Script', 26, [Drawing.FontStyle]::Bold)

# Kleuren uit het logo
$script:Pink      = [Drawing.Color]::FromArgb(227, 22, 111)
$script:PinkDark  = [Drawing.Color]::FromArgb(156, 15, 79)
$script:PinkLight = [Drawing.Color]::FromArgb(253, 236, 244)
$script:PinkSoft  = [Drawing.Color]::FromArgb(248, 200, 222)

function New-Button([string]$Text, [int]$Width = 150) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $Text; $b.Width = $Width; $b.Height = 30
    $b.FlatStyle = 'Flat'; $b.BackColor = $script:Pink; $b.ForeColor = [Drawing.Color]::White
    $b.FlatAppearance.BorderSize = 0
    $b.FlatAppearance.MouseOverBackColor = $script:PinkDark
    $b.FlatAppearance.MouseDownBackColor = $script:PinkDark
    $b.Cursor = [Windows.Forms.Cursors]::Hand
    return $b
}
function New-Label([string]$Text, [bool]$Auto = $true) {
    $l = New-Object Windows.Forms.Label
    $l.Text = $Text; $l.AutoSize = $Auto; $l.Margin = New-Object Windows.Forms.Padding(3, 8, 3, 0)
    return $l
}
function New-ListView([string[]]$Columns, [int[]]$Widths, [bool]$Check = $false) {
    $lv = New-Object Windows.Forms.ListView
    $lv.View = 'Details'; $lv.FullRowSelect = $true; $lv.CheckBoxes = $Check; $lv.Dock = 'Fill'; $lv.HideSelection = $false
    for ($i = 0; $i -lt $Columns.Count; $i++) { [void]$lv.Columns.Add($Columns[$i], $Widths[$i]) }
    return $lv
}
function New-Bar([string]$Dock = 'Top') {
    $p = New-Object Windows.Forms.FlowLayoutPanel
    $p.Dock = $Dock; $p.Height = 40; $p.Padding = New-Object Windows.Forms.Padding(2, 4, 2, 0); $p.WrapContents = $false
    return $p
}
function New-Tab([string]$Text) {
    $t = New-Object Windows.Forms.TabPage
    $t.Text = $Text; $t.Padding = New-Object Windows.Forms.Padding(6); $t.UseVisualStyleBackColor = $false; $t.BackColor = $script:PinkLight
    return $t
}
function Add-Ctl($Parent, [object[]]$Ctls) { foreach ($c in $Ctls) { [void]$Parent.Controls.Add($c) } }
function Get-SelectedTags($Lv, [bool]$UseChecks = $false) {
    $r = New-Object System.Collections.ArrayList
    if ($UseChecks) { foreach ($i in $Lv.CheckedItems) { [void]$r.Add($i.Tag) } }
    else { foreach ($i in $Lv.SelectedItems) { [void]$r.Add($i.Tag) } }
    return $r
}

$script:form = New-Object Windows.Forms.Form
$form.Text = "$($script:AppName) $($script:AppVersion) - zuigt je pc schoon"
$form.BackColor = $script:PinkLight
$form.Size = New-Object Drawing.Size(1180, 760)
$form.MinimumSize = New-Object Drawing.Size(940, 600)
$form.StartPosition = 'CenterScreen'
$form.Font = $script:FontUI
try {
    if (Test-Path -LiteralPath $script:IconFile) { $form.Icon = New-Object Drawing.Icon($script:IconFile) }
    else { $form.Icon = [Drawing.Icon]::ExtractAssociatedIcon((Join-Path $env:windir 'System32\cleanmgr.exe')) }
} catch { }

$statusStrip = New-Object Windows.Forms.StatusStrip
$script:lblStatus = New-Object Windows.Forms.ToolStripStatusLabel
$lblStatus.Spring = $true; $lblStatus.TextAlign = 'MiddleLeft'; $lblStatus.Text = 'Gereed'
$script:pbStatus = New-Object Windows.Forms.ToolStripProgressBar
$pbStatus.Width = 220
$pbStatus.Visible = $false
$statusStrip.BackColor = $script:Pink
$lblStatus.ForeColor = [Drawing.Color]::White
$statusStrip.Items.AddRange([Windows.Forms.ToolStripItem[]]@($lblStatus, $pbStatus))

$tabs = New-Object Windows.Forms.TabControl
$tabs.Dock = 'Fill'
$tabs.Padding = New-Object Drawing.Point(14, 6)

# ---------------------------------------------------------------------
#  Tab: Overzicht
# ---------------------------------------------------------------------
$tabHome = New-Tab 'Overzicht'
$homePanel = New-Object Windows.Forms.FlowLayoutPanel
$homePanel.Dock = 'Fill'; $homePanel.FlowDirection = 'TopDown'; $homePanel.WrapContents = $false; $homePanel.AutoScroll = $true
$homePanel.Padding = New-Object Windows.Forms.Padding(20)
$lblHomeTitle = New-Label 'Sucking Simone'; $lblHomeTitle.Font = $script:FontTitle; $lblHomeTitle.ForeColor = $script:PinkDark
$lblHomeSub = New-Label 'Zuigt al je rommel weg. Geen account, geen licentie, geen reclame.'
$lblHomeSub.ForeColor = $script:Pink; $lblHomeSub.Font = $script:FontMid
$lblHomeOS = New-Label ''
try {
    $os = Get-CimInstance Win32_OperatingSystem
    $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
    $lblHomeOS.Text = "{0} ({1})`n{2}`n{3} werkgeheugen" -f $os.Caption, $os.Version, $cpu, (Format-Size ([double]$os.TotalVisibleMemorySize * 1KB))
} catch { }
$homeBtns = New-Object Windows.Forms.FlowLayoutPanel
$homeBtns.AutoSize = $true; $homeBtns.Margin = New-Object Windows.Forms.Padding(0, 16, 0, 8)
$btnHealth = New-Button 'Snelle controle uitvoeren' 200
$btnHomeClean = New-Button 'Rommel opschonen' 160
$btnHomeClean.Enabled = $false
Add-Ctl $homeBtns @($btnHealth, $btnHomeClean)
$lblHealth = New-Label 'Klik op "Snelle controle uitvoeren" voor een overzicht van rommel, opstartprogramma''s, updates en schijfruimte.'
$lblHealth.Font = $script:FontMid
$lblHealth.MaximumSize = New-Object Drawing.Size(620, 0)
Add-Ctl $homePanel @($lblHomeTitle, $lblHomeSub, $lblHomeOS, $homeBtns, $lblHealth)
$picLogo = New-Object Windows.Forms.PictureBox
$picLogo.Dock = 'Left'; $picLogo.Width = 440; $picLogo.SizeMode = 'Zoom'; $picLogo.BackColor = [Drawing.Color]::Transparent
$picLogo.Padding = New-Object Windows.Forms.Padding(10)
if (Test-Path -LiteralPath $script:LogoFile) {
    try {
        $bytes = [IO.File]::ReadAllBytes($script:LogoFile)           # via geheugen, zodat het bestand niet vergrendeld raakt
        $picLogo.Image = [Drawing.Image]::FromStream((New-Object IO.MemoryStream(, $bytes)))
    } catch { }
}
Add-Ctl $tabHome @($homePanel, $picLogo)
$homePanel.BringToFront()

# ---------------------------------------------------------------------
#  Tab: Opschonen
# ---------------------------------------------------------------------
$tabClean = New-Tab 'Opschonen'
$splitClean = New-Object Windows.Forms.SplitContainer
$splitClean.Size = New-Object Drawing.Size(1100, 600)
$splitClean.Dock = 'Fill'; $splitClean.FixedPanel = 'Panel1'; $splitClean.SplitterDistance = 330
$script:treeClean = New-Object Windows.Forms.TreeView
$treeClean.CheckBoxes = $true; $treeClean.Dock = 'Fill'; $treeClean.HideSelection = $false
$script:lvClean = New-ListView @('Onderdeel', 'Bestanden', 'Grootte', 'Resultaat') @(330, 90, 110, 260)
$barClean = New-Bar 'Bottom'
$btnAnalyze = New-Button 'Analyseren' 120
$btnClean = New-Button 'Opschonen' 120
$btnCheckAll = New-Button 'Standaardselectie' 130
$script:lblCleanSum = New-Label ''
Add-Ctl $barClean @($btnAnalyze, $btnClean, $btnCheckAll, $lblCleanSum)
Add-Ctl $splitClean.Panel1 @($treeClean)
Add-Ctl $splitClean.Panel2 @($lvClean)
Add-Ctl $tabClean @($splitClean, $barClean)
$splitClean.BringToFront()

function Initialize-CleanTree([bool]$UseDefaults = $false) {
    $treeClean.BeginUpdate()
    $treeClean.Nodes.Clear()
    $cats = @($script:CleanItems | ForEach-Object { $_.Cat } | Select-Object -Unique)
    foreach ($c in $cats) {
        $cn = $treeClean.Nodes.Add($c)
        foreach ($it in @($script:CleanItems | Where-Object { $_.Cat -eq $c })) {
            $n = $cn.Nodes.Add($it.Name); $n.Tag = $it
            if (-not $UseDefaults -and $null -ne $script:Opt.Selected) { $n.Checked = ($script:Opt.Selected -contains $it.Key) }
            else { $n.Checked = $it.Default }
        }
        $allOn = $true; foreach ($x in $cn.Nodes) { if (-not $x.Checked) { $allOn = $false } }
        $cn.Checked = $allOn
        $cn.Expand()
    }
    $treeClean.EndUpdate()
    if ($treeClean.Nodes.Count -gt 0) { $treeClean.Nodes[0].EnsureVisible() }
}

$treeClean.add_AfterCheck({
    param($s, $e)
    if ($e.Action -eq [Windows.Forms.TreeViewAction]::Unknown) { return }
    $n = $e.Node
    if ($n.Nodes.Count -gt 0) {
        foreach ($c in $n.Nodes) { $c.Checked = $n.Checked }
    } else {
        if ($n.Checked -and $n.Tag -and $n.Tag.Warn) {
            $r = [Windows.Forms.MessageBox]::Show([string]$n.Tag.Warn, $script:AppName, 'OKCancel', 'Warning')
            if ($r -eq [Windows.Forms.DialogResult]::Cancel) { $n.Checked = $false; return }
        }
        $p = $n.Parent
        if ($p) { $all = $true; foreach ($c in $p.Nodes) { if (-not $c.Checked) { $all = $false } }; $p.Checked = $all }
    }
})
$btnAnalyze.add_Click({ [void](Invoke-CleanRun -Analyze $true) })
$btnClean.add_Click({ [void](Invoke-CleanRun -Analyze $false) })
$btnCheckAll.add_Click({ Initialize-CleanTree -UseDefaults $true })

# ---------------------------------------------------------------------
#  Tab: Register
# ---------------------------------------------------------------------
$tabReg = New-Tab 'Register'
$splitReg = New-Object Windows.Forms.SplitContainer
$splitReg.Size = New-Object Drawing.Size(1100, 600)
$splitReg.Dock = 'Fill'; $splitReg.FixedPanel = 'Panel1'; $splitReg.SplitterDistance = 270
$clbReg = New-Object Windows.Forms.CheckedListBox
$clbReg.Dock = 'Fill'; $clbReg.CheckOnClick = $true; $clbReg.IntegralHeight = $false
foreach ($k in $script:RegChecks.Keys) { $idx = $clbReg.Items.Add($k); $clbReg.SetItemChecked($idx, $script:RegChecks[$k].Default) }
$lvReg = New-ListView @('Probleem', 'Gegevens', 'Registersleutel', 'Waarde') @(300, 260, 380, 160) $true
$barReg = New-Bar 'Bottom'
$btnRegScan = New-Button 'Zoeken naar problemen' 170
$btnRegFix = New-Button 'Geselecteerde oplossen' 170
$btnRegAll = New-Button 'Alles (de)selecteren' 140
$btnRegRestore = New-Button 'Back-up terugzetten...' 160
$btnRegOpen = New-Button 'Openen in Regedit' 140
$lblRegSum = New-Label ''
Add-Ctl $barReg @($btnRegScan, $btnRegFix, $btnRegAll, $btnRegOpen, $btnRegRestore, $lblRegSum)
$lblRegInfo = New-Label "Voor elke reparatie wordt automatisch een .reg-back-up gemaakt in:`n$($script:BackupDir)" $false
$lblRegInfo.Dock = 'Bottom'; $lblRegInfo.Height = 50; $lblRegInfo.ForeColor = [Drawing.Color]::DimGray
Add-Ctl $splitReg.Panel1 @($clbReg, $lblRegInfo)
$clbReg.BringToFront()
Add-Ctl $splitReg.Panel2 @($lvReg)
Add-Ctl $tabReg @($splitReg, $barReg)
$splitReg.BringToFront()

$btnRegScan.add_Click({
    $script:RegIssues.Clear()
    $lvReg.Items.Clear()
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    $i = 0; $total = $clbReg.CheckedItems.Count
    foreach ($name in @($clbReg.CheckedItems)) {
        $i++; Set-Progress $i $total; Set-Status "Register controleren: $name"
        & $script:RegChecks[[string]$name].Fn
    }
    $lvReg.BeginUpdate()
    foreach ($is in $script:RegIssues) {
        $li = New-LVItem @("[$($is.Cat)] $($is.Problem)", $is.Data, $is.Key, $is.Value)
        $li.Tag = $is; $li.Checked = $true
        [void]$lvReg.Items.Add($li)
    }
    $lvReg.EndUpdate()
    Set-Progress 0 0; $form.Cursor = [Windows.Forms.Cursors]::Default
    $lblRegSum.Text = "$($script:RegIssues.Count) problemen gevonden"
    Set-Status $lblRegSum.Text
})
$btnRegAll.add_Click({
    $state = ($lvReg.CheckedItems.Count -lt $lvReg.Items.Count)
    $lvReg.BeginUpdate(); foreach ($i in $lvReg.Items) { $i.Checked = $state }; $lvReg.EndUpdate()
})
$btnRegFix.add_Click({
    $sel = @(Get-SelectedTags $lvReg $true)
    if ($sel.Count -eq 0) { Show-Info 'Er zijn geen problemen geselecteerd.'; return }
    if (-not (Confirm-Action "$($sel.Count) registerproblemen oplossen?`nEr wordt eerst een back-up gemaakt.")) { return }
    if ($script:Opt.RestorePointBeforeReg) { [void](New-RestorePointSafe 'Sucking Simone - voor registeropschoning') }
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    $r = Repair-RegIssues $sel
    $form.Cursor = [Windows.Forms.Cursors]::Default
    Show-Info ("{0} problemen opgelost, {1} mislukt.`n`nBack-up opgeslagen als:`n{2}" -f $r.Ok, $r.Fail, $r.Backup)
    $btnRegScan.PerformClick()
})
$btnRegOpen.add_Click({ if ($lvReg.SelectedItems.Count -gt 0) { Open-RegeditAt $lvReg.SelectedItems[0].Tag.Key } })
$btnRegRestore.add_Click({
    $dlg = New-Object Windows.Forms.OpenFileDialog
    $dlg.InitialDirectory = $script:BackupDir; $dlg.Filter = 'Registerbestanden (*.reg)|*.reg'
    if ($dlg.ShowDialog() -eq 'OK') {
        & reg.exe import "$($dlg.FileName)" 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { Show-Info 'De back-up is teruggezet.'; Write-Log "Register-back-up teruggezet: $($dlg.FileName)" }
        else { Show-Warn 'Terugzetten is (deels) mislukt.' }
    }
})

# ---------------------------------------------------------------------
#  Tab: Extra (met sub-tabs)
# ---------------------------------------------------------------------
$tabTools = New-Tab 'Extra'
$toolTabs = New-Object Windows.Forms.TabControl
$toolTabs.Dock = 'Fill'
$toolTabs.Multiline = $true
$toolTabs.Padding = New-Object Drawing.Point(10, 5)
Add-Ctl $tabTools @($toolTabs)

# ---- Programma's verwijderen ----
$tProg = New-Tab "Programma's verwijderen"
$lvProg = New-ListView @('Naam', 'Uitgever', 'Versie', 'Grootte', 'Geinstalleerd', 'Soort') @(330, 200, 110, 90, 100, 90)
$barProg = New-Bar 'Top'
$txtProgSearch = New-Object Windows.Forms.TextBox; $txtProgSearch.Width = 220; $txtProgSearch.Margin = New-Object Windows.Forms.Padding(3, 6, 3, 0)
$chkStore = New-Object Windows.Forms.CheckBox; $chkStore.Text = 'Store-apps tonen'; $chkStore.AutoSize = $true; $chkStore.Margin = New-Object Windows.Forms.Padding(8, 8, 3, 0)
$btnProgUn = New-Button 'Verwijderen' 110
$btnProgMod = New-Button 'Wijzigen/Repareren' 140
$btnProgEntry = New-Button 'Vermelding wissen' 130
$btnProgFolder = New-Button 'Map openen' 100
$btnProgRefresh = New-Button 'Vernieuwen' 100
Add-Ctl $barProg @((New-Label 'Zoeken:'), $txtProgSearch, $chkStore, $btnProgUn, $btnProgMod, $btnProgEntry, $btnProgFolder, $btnProgRefresh)
Add-Ctl $tProg @($lvProg, $barProg)
$lvProg.BringToFront()
$script:ProgList = @()

function Show-Programs {
    $f = $txtProgSearch.Text.Trim()
    $lvProg.BeginUpdate(); $lvProg.Items.Clear()
    foreach ($p in $script:ProgList) {
        if ($f -and ($p.Name -notlike "*$f*") -and ($p.Publisher -notlike "*$f*")) { continue }
        $li = New-LVItem @($p.Name, $p.Publisher, $p.Version, (Format-Size $p.Size), $p.Date, $p.Type)
        $li.Tag = $p
        [void]$lvProg.Items.Add($li)
    }
    $lvProg.EndUpdate()
    Set-Status "$($lvProg.Items.Count) programma's"
}
function Update-Programs {
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor; Set-Status "Programma's ophalen..."
    $script:ProgList = Get-InstalledPrograms $chkStore.Checked
    Show-Programs
    $form.Cursor = [Windows.Forms.Cursors]::Default
}
$txtProgSearch.add_TextChanged({ Show-Programs })
$chkStore.add_CheckedChanged({ Update-Programs })
$btnProgRefresh.add_Click({ Update-Programs })
$lvProg.add_DoubleClick({ $btnProgUn.PerformClick() })
$btnProgUn.add_Click({
    if ($lvProg.SelectedItems.Count -eq 0) { return }
    $p = $lvProg.SelectedItems[0].Tag
    if (-not (Confirm-Action "Wil je '$($p.Name)' verwijderen?")) { return }
    try {
        if ($p.Type -eq 'Store-app') {
            Remove-AppxPackage -Package $p.Package -ErrorAction Stop
        } else {
            $us = $p.Uninstall
            if (-not $us) { Show-Warn 'Dit programma heeft geen verwijderopdracht. Gebruik eventueel "Vermelding wissen".'; return }
            if ($us -match '(?i)msiexec(\.exe)?\s+/I\s*\{') { $us = $us -replace '(?i)/I\s*\{', '/X{' }
            Set-Status "Bezig met verwijderen van $($p.Name)..."
            $proc = Start-Process -FilePath cmd.exe -ArgumentList "/c `"$us`"" -PassThru
            while (-not $proc.HasExited) { Start-Sleep -Milliseconds 300; [Windows.Forms.Application]::DoEvents() }
        }
        Write-Log "Programma verwijderd: $($p.Name)"
    } catch { Show-Warn "Verwijderen mislukt: $($_.Exception.Message)" }
    Update-Programs
})
$btnProgMod.add_Click({
    if ($lvProg.SelectedItems.Count -eq 0) { return }
    $p = $lvProg.SelectedItems[0].Tag
    $cmd = $p.Modify
    if (-not $cmd -and $p.Uninstall -match '(?i)msiexec.*(\{[0-9A-F\-]{36}\})') { $cmd = "msiexec.exe /I$($Matches[1])" }
    if (-not $cmd) { Show-Info 'Dit programma biedt geen wijzig- of reparatieoptie.'; return }
    Start-Process -FilePath cmd.exe -ArgumentList "/c `"$cmd`""
})
$btnProgEntry.add_Click({
    if ($lvProg.SelectedItems.Count -eq 0) { return }
    $p = $lvProg.SelectedItems[0].Tag
    if (-not $p.Key) { Show-Info 'Alleen beschikbaar voor bureaubladprogramma''s.'; return }
    if (-not (Confirm-Action "Alleen de vermelding van '$($p.Name)' uit de lijst wissen?`nHet programma zelf wordt niet verwijderd. Er wordt een back-up gemaakt.")) { return }
    $bk = Backup-RegKeys @($p.Key)
    $idx = $p.Key.LastIndexOf('\'); $pk = Open-RegKey $p.Key.Substring(0, $idx) $true
    if ($pk) { $pk.DeleteSubKeyTree($p.Key.Substring($idx + 1), $false); $pk.Close() }
    Write-Log "Programmavermelding gewist: $($p.Name) (back-up $bk)"
    Update-Programs
})
$btnProgFolder.add_Click({
    if ($lvProg.SelectedItems.Count -eq 0) { return }
    $p = $lvProg.SelectedItems[0].Tag
    if ($p.Location -and (Test-Path -LiteralPath $p.Location)) { Open-InExplorer $p.Location } else { Show-Info 'Installatiemap onbekend.' }
})

# ---- Software-updates ----
$tUpd = New-Tab 'Software-updates'
$lvUpd = New-ListView @('Naam', 'Id', 'Huidige versie', 'Nieuwe versie', 'Bron') @(300, 260, 130, 130, 80) $true
$barUpd = New-Bar 'Top'
$btnUpdCheck = New-Button 'Controleren op updates' 170
$btnUpdSel = New-Button 'Geselecteerde bijwerken' 170
$btnUpdAll = New-Button 'Alles bijwerken' 130
$lblUpd = New-Label 'Werkt via winget (ingebouwd in Windows 10/11).'
Add-Ctl $barUpd @($btnUpdCheck, $btnUpdSel, $btnUpdAll, $lblUpd)
Add-Ctl $tUpd @($lvUpd, $barUpd)
$lvUpd.BringToFront()

function Update-UpdateList {
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor; Set-Status 'Zoeken naar software-updates (winget)...'
    $lvUpd.Items.Clear()
    $u = Get-WingetUpgrades
    $form.Cursor = [Windows.Forms.Cursors]::Default
    if ($null -eq $u) { Show-Warn "winget is niet gevonden.`nInstalleer 'App Installer' (App-installatieprogramma) via de Microsoft Store."; Set-Status 'winget niet gevonden'; return -1 }
    $lvUpd.BeginUpdate()
    foreach ($x in $u) { $li = New-LVItem @($x.Name, $x.Id, $x.Version, $x.Available, $x.Source); $li.Tag = $x; $li.Checked = $true; [void]$lvUpd.Items.Add($li) }
    $lvUpd.EndUpdate()
    Set-Status "$($u.Count) updates beschikbaar"
    return $u.Count
}
$btnUpdCheck.add_Click({ [void](Update-UpdateList) })
$btnUpdSel.add_Click({
    $sel = @(Get-SelectedTags $lvUpd $true)
    if ($sel.Count -eq 0) { Show-Info 'Vink eerst een of meer programma''s aan.'; return }
    $wg = Get-WingetPath
    $ids = ($sel | ForEach-Object { "'" + ($_.Id -replace "'", "''") + "'" }) -join ','
    $cmd = "`$ids = @($ids); foreach(`$i in `$ids){ Write-Host ('==> ' + `$i) -ForegroundColor Cyan; & '$wg' upgrade --id `$i -e --accept-source-agreements --accept-package-agreements --silent }; Write-Host ''; Write-Host 'Klaar. Dit venster sluit over 5 seconden.'; Start-Sleep 5"
    Set-Status 'Updates worden geinstalleerd (zie het aparte venster)...'
    Start-EncodedPowerShell $cmd $true
    Write-Log "Software bijgewerkt: $ids"
    [void](Update-UpdateList)
})
$btnUpdAll.add_Click({
    $wg = Get-WingetPath
    if (-not $wg) { Show-Warn 'winget is niet gevonden.'; return }
    if (-not (Confirm-Action 'Alle beschikbare updates installeren?')) { return }
    $cmd = "& '$wg' upgrade --all --include-unknown --accept-source-agreements --accept-package-agreements --silent; Write-Host ''; Write-Host 'Klaar. Dit venster sluit over 5 seconden.'; Start-Sleep 5"
    Set-Status 'Alle updates worden geinstalleerd (zie het aparte venster)...'
    Start-EncodedPowerShell $cmd $true
    Write-Log 'Alle software bijgewerkt via winget'
    [void](Update-UpdateList)
})

# ---- Stuurprogramma's ----
$tDrv = New-Tab "Stuurprogramma's"
$lvDrv = New-ListView @('Apparaat', 'Fabrikant', 'Versie', 'Datum', 'Klasse') @(340, 200, 140, 100, 130)
$barDrv = New-Bar 'Top'
$btnDrvLoad = New-Button 'Lijst laden' 100
$btnDrvWU = New-Button 'Driver-updates zoeken (Windows Update)' 260
$btnDrvBackup = New-Button "Back-up van stuurprogramma's..." 210
$btnDrvMgr = New-Button 'Apparaatbeheer' 120
Add-Ctl $barDrv @($btnDrvLoad, $btnDrvWU, $btnDrvBackup, $btnDrvMgr)
Add-Ctl $tDrv @($lvDrv, $barDrv)
$lvDrv.BringToFront()
$btnDrvLoad.add_Click({
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor; Set-Status "Stuurprogramma's ophalen..."
    $lvDrv.BeginUpdate(); $lvDrv.Items.Clear()
    try {
        foreach ($d in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop | Where-Object { $_.DeviceName } | Sort-Object DeviceName)) {
            $dt = ''; if ($d.DriverDate) { $dt = ([datetime]$d.DriverDate).ToString('dd-MM-yyyy') }
            [void]$lvDrv.Items.Add((New-LVItem @($d.DeviceName, $d.Manufacturer, $d.DriverVersion, $dt, $d.DeviceClass)))
        }
    } catch { }
    $lvDrv.EndUpdate(); $form.Cursor = [Windows.Forms.Cursors]::Default
    Set-Status "$($lvDrv.Items.Count) stuurprogramma's"
})
$btnDrvWU.add_Click({ Start-Process 'ms-settings:windowsupdate-optionalupdates' })
$btnDrvMgr.add_Click({ Start-Process devmgmt.msc })
$btnDrvBackup.add_Click({
    $dlg = New-Object Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Kies een (lege) map voor de back-up van alle stuurprogramma's van derden"
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $dest = $dlg.SelectedPath -replace "'", "''"
    Start-EncodedPowerShell "Write-Host 'Stuurprogramma''s exporteren...'; Export-WindowsDriver -Online -Destination '$dest' | Out-Null; Write-Host 'Klaar.'; Start-Sleep 4" $true
    Open-InExplorer $dlg.SelectedPath
})

# ---- Opstarten ----
$tStart = New-Tab 'Opstarten'
$lvStart = New-ListView @('Status', 'Naam', 'Locatie', 'Opdracht') @(90, 230, 220, 520)
$barStart = New-Bar 'Top'
$btnStOn = New-Button 'Inschakelen' 100
$btnStOff = New-Button 'Uitschakelen' 100
$btnStDel = New-Button 'Verwijderen' 100
$btnStLoc = New-Button 'Locatie openen' 120
$btnStRef = New-Button 'Vernieuwen' 100
Add-Ctl $barStart @($btnStOn, $btnStOff, $btnStDel, $btnStLoc, $btnStRef)
Add-Ctl $tStart @($lvStart, $barStart)
$lvStart.BringToFront()

function Update-Startup {
    $lvStart.BeginUpdate(); $lvStart.Items.Clear()
    foreach ($e in (Get-StartupEntries)) {
        $st = 'Uit'; if ($e.Enabled) { $st = 'Aan' }
        $li = New-LVItem @($st, $e.Name, $e.Location, $e.Command); $li.Tag = $e
        if (-not $e.Enabled) { $li.ForeColor = [Drawing.Color]::Gray }
        [void]$lvStart.Items.Add($li)
    }
    $lvStart.EndUpdate()
}
function Set-StartupEnabled([bool]$On) {
    foreach ($e in (Get-SelectedTags $lvStart)) {
        try {
            if ($e.Kind -eq 'Task') {
                if ($On) { Enable-ScheduledTask -TaskName $e.TaskName -TaskPath $e.TaskPath -ErrorAction Stop | Out-Null }
                else { Disable-ScheduledTask -TaskName $e.TaskName -TaskPath $e.TaskPath -ErrorAction Stop | Out-Null }
            } else { Set-ApprovedState $e.Approved $e.ApprovedName $On }
            Write-Log ("Opstartitem {0}: {1}" -f ($(if ($On) { 'ingeschakeld' } else { 'uitgeschakeld' })), $e.Name)
        } catch { Show-Warn "Kon '$($e.Name)' niet wijzigen: $($_.Exception.Message)" }
    }
    Update-Startup
}
$btnStOn.add_Click({ Set-StartupEnabled $true })
$btnStOff.add_Click({ Set-StartupEnabled $false })
$btnStRef.add_Click({ Update-Startup })
$btnStDel.add_Click({
    $sel = @(Get-SelectedTags $lvStart)
    if ($sel.Count -eq 0) { return }
    if (-not (Confirm-Action "$($sel.Count) opstartitem(s) definitief verwijderen?`nTip: uitschakelen is omkeerbaar, verwijderen niet.")) { return }
    foreach ($e in $sel) {
        try {
            switch ($e.Kind) {
                'Run' {
                    [void](Backup-RegKeys @($e.Key))
                    $k = Open-RegKey $e.Key $true; if ($k) { $k.DeleteValue($e.Name, $false); $k.Close() }
                    $a = Open-RegKey $e.Approved $true; if ($a) { $a.DeleteValue($e.ApprovedName, $false); $a.Close() }
                }
                'Folder' { Remove-ToRecycleBin $e.Path }
                'Task'   { Unregister-ScheduledTask -TaskName $e.TaskName -TaskPath $e.TaskPath -Confirm:$false -ErrorAction Stop }
            }
            Write-Log "Opstartitem verwijderd: $($e.Name)"
        } catch { Show-Warn "Kon '$($e.Name)' niet verwijderen: $($_.Exception.Message)" }
    }
    Update-Startup
})
$btnStLoc.add_Click({
    if ($lvStart.SelectedItems.Count -eq 0) { return }
    $e = $lvStart.SelectedItems[0].Tag
    switch ($e.Kind) {
        'Run'    { Open-RegeditAt $e.Key }
        'Folder' { Open-InExplorer $e.Path }
        'Task'   { Start-Process taskschd.msc }
    }
})

# ---- Contextmenu ----
$tCtx = New-Tab 'Contextmenu'
$lvCtx = New-ListView @('Status', 'Naam', 'Waar', 'Omschrijving', 'Bestand') @(70, 220, 140, 230, 400)
$barCtx = New-Bar 'Top'
$btnCxOn = New-Button 'Inschakelen' 100
$btnCxOff = New-Button 'Uitschakelen' 100
$btnCxRef = New-Button 'Vernieuwen' 100
$lblCx = New-Label 'Uitbreidingen in het klassieke rechtermuisknopmenu van Verkenner.'
Add-Ctl $barCtx @($btnCxOn, $btnCxOff, $btnCxRef, $lblCx)
Add-Ctl $tCtx @($lvCtx, $barCtx)
$lvCtx.BringToFront()
function Update-Context {
    $lvCtx.BeginUpdate(); $lvCtx.Items.Clear()
    foreach ($e in (Get-ContextMenuEntries)) {
        $st = 'Uit'; if ($e.Enabled) { $st = 'Aan' }
        $li = New-LVItem @($st, $e.Name, $e.Where, $e.Desc, $e.File); $li.Tag = $e
        if (-not $e.Enabled) { $li.ForeColor = [Drawing.Color]::Gray }
        [void]$lvCtx.Items.Add($li)
    }
    $lvCtx.EndUpdate()
}
function Set-ContextEnabled([bool]$On) {
    foreach ($e in (Get-SelectedTags $lvCtx)) {
        if (-not $e.Toggleable) { Show-Info "'$($e.Name)' kan niet worden in- of uitgeschakeld."; continue }
        try {
            $k = [Microsoft.Win32.Registry]::ClassesRoot.OpenSubKey($e.Key, $true)
            $v = $e.Default.TrimStart('-')
            if (-not $On) { $v = '-' + $v }
            $k.SetValue('', $v); $k.Close()
            Write-Log "Contextmenu $($e.Name): $v"
        } catch { Show-Warn "Kon '$($e.Name)' niet wijzigen: $($_.Exception.Message)" }
    }
    Update-Context
}
$btnCxOn.add_Click({ Set-ContextEnabled $true })
$btnCxOff.add_Click({ Set-ContextEnabled $false })
$btnCxRef.add_Click({ Update-Context })

# ---- Browser-extensies ----
$tExt = New-Tab 'Browser-extensies'
$lvExt = New-ListView @('Browser', 'Profiel', 'Naam', 'Versie', 'Id') @(130, 120, 330, 90, 300)
$barExt = New-Bar 'Top'
$btnExRef = New-Button 'Vernieuwen' 100
$btnExDel = New-Button 'Verwijderen' 100
$btnExDir = New-Button 'Map openen' 100
Add-Ctl $barExt @($btnExRef, $btnExDel, $btnExDir, (New-Label 'Sluit de browser voordat je extensies verwijdert.'))
Add-Ctl $tExt @($lvExt, $barExt)
$lvExt.BringToFront()
function Update-Extensions {
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    $lvExt.BeginUpdate(); $lvExt.Items.Clear()
    foreach ($e in (Get-BrowserExtensions)) { $li = New-LVItem @($e.Browser, $e.Profile, $e.Name, $e.Version, $e.Id); $li.Tag = $e; [void]$lvExt.Items.Add($li) }
    $lvExt.EndUpdate(); $form.Cursor = [Windows.Forms.Cursors]::Default
    Set-Status "$($lvExt.Items.Count) extensies gevonden"
}
$btnExRef.add_Click({ Update-Extensions })
$btnExDir.add_Click({ if ($lvExt.SelectedItems.Count -gt 0) { Open-InExplorer $lvExt.SelectedItems[0].Tag.Path } })
$btnExDel.add_Click({
    $sel = @(Get-SelectedTags $lvExt)
    if ($sel.Count -eq 0) { return }
    if (-not (Confirm-Action "$($sel.Count) extensie(s) verwijderen?")) { return }
    $sel = Resolve-RunningApps @($sel)
    if ($null -eq $sel) { return }
    foreach ($e in @($sel)) {
        try {
            Remove-Item -LiteralPath $e.Path -Recurse -Force -ErrorAction Stop
            if ($e.Kind -eq 'Chromium') {
                foreach ($sub in @('Local Extension Settings', 'Sync Extension Settings', 'Managed Extension Settings')) {
                    $p = Join-Path $e.ProfileDir "$sub\$($e.Id)"
                    if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
                }
            }
            Write-Log "Extensie verwijderd: $($e.Browser) - $($e.Name)"
        } catch { Show-Warn "Kon '$($e.Name)' niet verwijderen: $($_.Exception.Message)" }
    }
    Update-Extensions
})

# ---- Schijfanalyse ----
$tDisk = New-Tab 'Schijfanalyse'
$barDisk = New-Bar 'Top'
$txtDiskPath = New-Object Windows.Forms.TextBox; $txtDiskPath.Width = 300; $txtDiskPath.Text = "$env:SystemDrive\"; $txtDiskPath.Margin = New-Object Windows.Forms.Padding(3, 6, 3, 0)
$btnDiskBrowse = New-Button 'Bladeren...' 90
$btnDiskRun = New-Button 'Analyseren' 100
$btnDiskStop = New-Button 'Stoppen' 80
$btnDiskShow = New-Button 'Tonen in Verkenner' 140
$btnDiskDel = New-Button 'Naar prullenbak' 120
Add-Ctl $barDisk @((New-Label 'Map:'), $txtDiskPath, $btnDiskBrowse, $btnDiskRun, $btnDiskStop, $btnDiskShow, $btnDiskDel)
$splitDisk = New-Object Windows.Forms.SplitContainer
$splitDisk.Size = New-Object Drawing.Size(1000, 600)
$splitDisk.Dock = 'Fill'; $splitDisk.FixedPanel = 'Panel1'; $splitDisk.SplitterDistance = 340
$lvDiskCat = New-ListView @('Categorie', 'Bestanden', 'Grootte', '%') @(130, 80, 80, 45)
$lvDiskFiles = New-ListView @('Bestand', 'Grootte', 'Gewijzigd', 'Map') @(260, 90, 120, 420)
Add-Ctl $splitDisk.Panel1 @($lvDiskCat)
Add-Ctl $splitDisk.Panel2 @($lvDiskFiles)
Add-Ctl $tDisk @($splitDisk, $barDisk)
$splitDisk.BringToFront()
$script:DiskBig = New-Object System.Collections.Generic.List[IO.FileInfo]

function Show-DiskFiles([string]$Cat) {
    $lvDiskFiles.BeginUpdate(); $lvDiskFiles.Items.Clear()
    $src = $script:DiskBig
    $n = 0
    foreach ($f in $src) {
        if ($Cat -and $Cat -ne 'Alles') {
            $c = $script:ExtCat[$f.Extension.ToLower()]; if (-not $c) { $c = 'Overig' }
            if ($c -ne $Cat) { continue }
        }
        $li = New-LVItem @($f.Name, (Format-Size $f.Length), $f.LastWriteTime.ToString('dd-MM-yyyy'), $f.DirectoryName); $li.Tag = $f.FullName
        [void]$lvDiskFiles.Items.Add($li)
        $n++; if ($n -ge 1500) { break }
    }
    $lvDiskFiles.EndUpdate()
}
$btnDiskBrowse.add_Click({
    $dlg = New-Object Windows.Forms.FolderBrowserDialog
    if ($dlg.ShowDialog() -eq 'OK') { $txtDiskPath.Text = $dlg.SelectedPath }
})
$btnDiskStop.add_Click({ $script:CancelWalk = $true })
$btnDiskRun.add_Click({
    $root = $txtDiskPath.Text.Trim()
    if (-not (Test-Path -LiteralPath $root)) { Show-Warn 'Deze map bestaat niet.'; return }
    $script:DiskStats = @{}
    $script:DiskTotal = 0L
    $script:DiskBig.Clear()
    $lvDiskCat.Items.Clear(); $lvDiskFiles.Items.Clear()
    $form.Cursor = [Windows.Forms.Cursors]::AppStarting
    $count = Invoke-FileWalk $root {
        param($f)
        $c = $script:ExtCat[$f.Extension.ToLower()]; if (-not $c) { $c = 'Overig' }
        $st = $script:DiskStats[$c]
        if (-not $st) { $st = @{ N = 0; B = 0L }; $script:DiskStats[$c] = $st }
        $st.N++; $st.B += $f.Length
        $script:DiskTotal += $f.Length
        if ($f.Length -ge 1MB) { $script:DiskBig.Add($f) }
    } 'Schijfanalyse'
    $form.Cursor = [Windows.Forms.Cursors]::Default
    $sorted = @($script:DiskBig | Sort-Object Length -Descending)
    $script:DiskBig.Clear(); foreach ($f in $sorted) { $script:DiskBig.Add($f) }
    $lvDiskCat.BeginUpdate()
    $li = New-LVItem @('Alles', ('{0:N0}' -f $count), (Format-Size $script:DiskTotal), '100'); $li.Tag = 'Alles'; [void]$lvDiskCat.Items.Add($li)
    foreach ($kv in @($script:DiskStats.GetEnumerator() | Sort-Object { $_.Value.B } -Descending)) {
        $pct = 0; if ($script:DiskTotal -gt 0) { $pct = [Math]::Round(100 * $kv.Value.B / $script:DiskTotal, 1) }
        $li = New-LVItem @($kv.Key, ('{0:N0}' -f $kv.Value.N), (Format-Size $kv.Value.B), $pct); $li.Tag = $kv.Key
        [void]$lvDiskCat.Items.Add($li)
    }
    $lvDiskCat.EndUpdate()
    Show-DiskFiles 'Alles'
    Set-Status ("Analyse klaar: {0:N0} bestanden, {1}" -f $count, (Format-Size $script:DiskTotal))
})
$lvDiskCat.add_SelectedIndexChanged({ if ($lvDiskCat.SelectedItems.Count -gt 0) { Show-DiskFiles ([string]$lvDiskCat.SelectedItems[0].Tag) } })
$btnDiskShow.add_Click({ if ($lvDiskFiles.SelectedItems.Count -gt 0) { Open-InExplorer $lvDiskFiles.SelectedItems[0].Tag } })
$lvDiskFiles.add_DoubleClick({ $btnDiskShow.PerformClick() })
$btnDiskDel.add_Click({
    $sel = @(Get-SelectedTags $lvDiskFiles)
    if ($sel.Count -eq 0) { return }
    if (-not (Confirm-Action "$($sel.Count) bestand(en) naar de prullenbak verplaatsen?")) { return }
    foreach ($p in $sel) { try { Remove-ToRecycleBin $p } catch { } }
    foreach ($li in @($lvDiskFiles.SelectedItems)) { if (-not (Test-Path -LiteralPath $li.Tag)) { $lvDiskFiles.Items.Remove($li) } }
})

# ---- Dubbele bestanden ----
$tDup = New-Tab 'Dubbele bestanden'
$barDup = New-Bar 'Top'
$barDup.WrapContents = $true; $barDup.Height = 74
$txtDupPath = New-Object Windows.Forms.TextBox; $txtDupPath.Width = 260; $txtDupPath.Text = $env:USERPROFILE; $txtDupPath.Margin = New-Object Windows.Forms.Padding(3, 6, 3, 0)
$btnDupBrowse = New-Button 'Bladeren...' 90
$numDupMin = New-Object Windows.Forms.NumericUpDown; $numDupMin.Maximum = 10000000; $numDupMin.Value = 100; $numDupMin.Width = 80; $numDupMin.Margin = New-Object Windows.Forms.Padding(3, 6, 3, 0)
function New-Check([string]$Text, [bool]$On) { $c = New-Object Windows.Forms.CheckBox; $c.Text = $Text; $c.Checked = $On; $c.AutoSize = $true; $c.Margin = New-Object Windows.Forms.Padding(6, 8, 3, 0); return $c }
$chkDupName = New-Check 'Naam' $false
$chkDupSize = New-Check 'Grootte' $true
$chkDupDate = New-Check 'Datum' $false
$chkDupHash = New-Check 'Inhoud' $true
$chkDupHidden = New-Check 'Verborgen/systeem overslaan' $true
$btnDupRun = New-Button 'Zoeken' 80
$btnDupStop = New-Button 'Stoppen' 80
Add-Ctl $barDup @((New-Label 'Map:'), $txtDupPath, $btnDupBrowse, (New-Label 'Min. KB:'), $numDupMin, (New-Label 'Vergelijk op:'), $chkDupName, $chkDupSize, $chkDupDate, $chkDupHash, $chkDupHidden, $btnDupRun, $btnDupStop)
$barDup2 = New-Bar 'Bottom'
$btnDupMark = New-Button 'Alles behalve de eerste selecteren' 230
$btnDupClear = New-Button 'Selectie wissen' 120
$btnDupDel = New-Button 'Geselecteerde naar prullenbak' 210
$btnDupShow = New-Button 'Tonen in Verkenner' 140
$lblDup = New-Label ''
Add-Ctl $barDup2 @($btnDupMark, $btnDupClear, $btnDupDel, $btnDupShow, $lblDup)
$lvDup = New-ListView @('Bestand', 'Map', 'Grootte', 'Gewijzigd') @(260, 520, 100, 130) $true
$lvDup.ShowGroups = $true
Add-Ctl $tDup @($lvDup, $barDup, $barDup2)
$lvDup.BringToFront()

$btnDupBrowse.add_Click({ $dlg = New-Object Windows.Forms.FolderBrowserDialog; if ($dlg.ShowDialog() -eq 'OK') { $txtDupPath.Text = $dlg.SelectedPath } })
$btnDupStop.add_Click({ $script:CancelWalk = $true })
$btnDupRun.add_Click({
    $root = $txtDupPath.Text.Trim()
    if (-not (Test-Path -LiteralPath $root)) { Show-Warn 'Deze map bestaat niet.'; return }
    if (-not ($chkDupName.Checked -or $chkDupSize.Checked -or $chkDupDate.Checked -or $chkDupHash.Checked)) { Show-Info 'Kies minstens een vergelijkingscriterium.'; return }
    $script:DupMin = [long]$numDupMin.Value * 1KB
    $script:DupSkipHidden = $chkDupHidden.Checked
    $script:DupKeyName = $chkDupName.Checked
    $script:DupKeySize = ($chkDupSize.Checked -or $chkDupHash.Checked)
    $script:DupKeyDate = $chkDupDate.Checked
    $script:DupGroups = @{}
    $lvDup.Items.Clear(); $lvDup.Groups.Clear()
    $form.Cursor = [Windows.Forms.Cursors]::AppStarting
    [void](Invoke-FileWalk $root {
        param($f)
        if ($f.Length -lt $script:DupMin -or $f.Length -eq 0) { return }
        if ($script:DupSkipHidden -and ($f.Attributes -band ([IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System))) { return }
        $k = ''
        if ($script:DupKeySize) { $k += [string]$f.Length + '|' }
        if ($script:DupKeyName) { $k += $f.Name.ToLowerInvariant() + '|' }
        if ($script:DupKeyDate) { $k += [string]$f.LastWriteTimeUtc.Ticks }
        $g = $script:DupGroups[$k]
        if (-not $g) { $g = New-Object System.Collections.Generic.List[IO.FileInfo]; $script:DupGroups[$k] = $g }
        $g.Add($f)
    } 'Bestanden verzamelen')
    $groups = @($script:DupGroups.Values | Where-Object { $_.Count -gt 1 })
    if ($chkDupHash.Checked -and -not $script:CancelWalk) {
        $final = New-Object System.Collections.ArrayList
        $gi = 0
        foreach ($g in $groups) {
            $gi++; Set-Progress $gi $groups.Count
            Set-Status ("Inhoud vergelijken: groep {0} van {1}" -f $gi, $groups.Count)
            if ($script:CancelWalk) { break }
            $byHash = @{}
            foreach ($f in $g) {
                try { $h = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256 -ErrorAction Stop).Hash } catch { continue }
                if (-not $byHash[$h]) { $byHash[$h] = New-Object System.Collections.Generic.List[IO.FileInfo] }
                $byHash[$h].Add($f)
            }
            foreach ($hg in $byHash.Values) { if ($hg.Count -gt 1) { [void]$final.Add($hg) } }
        }
        $groups = @($final)
    }
    Set-Progress 0 0
    $groups = @($groups | Sort-Object { $_[0].Length * $_.Count } -Descending)
    $lvDup.BeginUpdate()
    $n = 0; $waste = 0L
    foreach ($g in $groups) {
        $n++
        $waste += $g[0].Length * ($g.Count - 1)
        $grp = New-Object Windows.Forms.ListViewGroup(("Groep {0}: {1} x {2}" -f $n, $g.Count, (Format-Size $g[0].Length)))
        [void]$lvDup.Groups.Add($grp)
        foreach ($f in $g) {
            $li = New-LVItem @($f.Name, $f.DirectoryName, (Format-Size $f.Length), $f.LastWriteTime.ToString('dd-MM-yyyy HH:mm'))
            $li.Tag = $f.FullName; $li.Group = $grp
            [void]$lvDup.Items.Add($li)
        }
        if ($n -ge 3000) { break }
    }
    $lvDup.EndUpdate()
    $form.Cursor = [Windows.Forms.Cursors]::Default
    $lblDup.Text = "{0} groepen met dubbele bestanden, {1} te winnen" -f $groups.Count, (Format-Size $waste)
    Set-Status $lblDup.Text
})
$btnDupMark.add_Click({
    $lvDup.BeginUpdate()
    foreach ($g in $lvDup.Groups) { $first = $true; foreach ($li in $g.Items) { $li.Checked = -not $first; $first = $false } }
    $lvDup.EndUpdate()
})
$btnDupClear.add_Click({ $lvDup.BeginUpdate(); foreach ($li in $lvDup.Items) { $li.Checked = $false }; $lvDup.EndUpdate() })
$btnDupShow.add_Click({ if ($lvDup.SelectedItems.Count -gt 0) { Open-InExplorer $lvDup.SelectedItems[0].Tag } })
$btnDupDel.add_Click({
    $items = @($lvDup.CheckedItems)
    if ($items.Count -eq 0) { Show-Info 'Vink eerst de bestanden aan die weg mogen.'; return }
    foreach ($g in $lvDup.Groups) {
        $all = $true; foreach ($li in $g.Items) { if (-not $li.Checked) { $all = $false } }
        if ($all -and $g.Items.Count -gt 0) { if (-not (Confirm-Action "In '$($g.Header)' zijn ALLE exemplaren geselecteerd. Toch doorgaan?")) { return } else { break } }
    }
    if (-not (Confirm-Action "$($items.Count) bestand(en) naar de prullenbak verplaatsen?")) { return }
    foreach ($li in $items) { try { Remove-ToRecycleBin $li.Tag; $lvDup.Items.Remove($li) } catch { } }
    Write-Log "Dubbele bestanden: $($items.Count) naar prullenbak"
})

# ---- Systeemherstel ----
$tRest = New-Tab 'Systeemherstel'
$lvRest = New-ListView @('Datum en tijd', 'Omschrijving', 'Soort', 'Nr.') @(160, 420, 180, 60)
$barRest = New-Bar 'Top'
$btnRsRef = New-Button 'Vernieuwen' 100
$btnRsNew = New-Button 'Herstelpunt maken' 140
$btnRsDel = New-Button 'Verwijderen' 100
$btnRsOpen = New-Button 'Systeemherstel openen' 160
$btnRsCfg = New-Button 'Systeembescherming...' 160
Add-Ctl $barRest @($btnRsRef, $btnRsNew, $btnRsDel, $btnRsOpen, $btnRsCfg)
Add-Ctl $tRest @($lvRest, $barRest)
$lvRest.BringToFront()
function Update-Restore {
    $lvRest.BeginUpdate(); $lvRest.Items.Clear()
    $script:RestoreList = Get-RestorePointList
    foreach ($r in @($script:RestoreList | Sort-Object Time -Descending)) {
        $li = New-LVItem @($r.Time.ToString('dd-MM-yyyy HH:mm'), $r.Desc, $r.Type, $r.Seq); $li.Tag = $r
        [void]$lvRest.Items.Add($li)
    }
    $lvRest.EndUpdate()
    if ($lvRest.Items.Count -eq 0) { Set-Status 'Geen herstelpunten gevonden (of Systeembescherming staat uit).' }
}
$btnRsRef.add_Click({ Update-Restore })
$btnRsNew.add_Click({
    $d = [Microsoft.VisualBasic.Interaction]::InputBox('Omschrijving van het herstelpunt:', $script:AppName, 'Handmatig herstelpunt (Sucking Simone)')
    if ($d) { $form.Cursor = [Windows.Forms.Cursors]::WaitCursor; [void](New-RestorePointSafe $d); $form.Cursor = [Windows.Forms.Cursors]::Default; Update-Restore }
})
$btnRsDel.add_Click({
    $sel = @(Get-SelectedTags $lvRest)
    if ($sel.Count -eq 0) { return }
    $newest = ($script:RestoreList | Measure-Object -Property Seq -Maximum).Maximum
    if ($sel | Where-Object { $_.Seq -eq $newest }) { Show-Warn 'Het meest recente herstelpunt kan niet worden verwijderd (veiligheidsmaatregel).'; return }
    if (-not (Confirm-Action "$($sel.Count) herstelpunt(en) verwijderen?")) { return }
    $shadows = @(Get-CimInstance Win32_ShadowCopy -ErrorAction SilentlyContinue)
    $fail = 0
    foreach ($r in $sel) {
        $best = $null; $bd = [double]::MaxValue
        foreach ($s in $shadows) { $d = [Math]::Abs(($s.InstallDate - $r.Time).TotalMinutes); if ($d -lt $bd) { $bd = $d; $best = $s } }
        if ($best -and $bd -le 15) { & vssadmin.exe delete shadows "/Shadow=$($best.ID)" /Quiet | Out-Null; Write-Log "Herstelpunt verwijderd: $($r.Desc)" }
        else { $fail++ }
    }
    if ($fail -gt 0) { Show-Warn "$fail herstelpunt(en) konden niet aan een schaduwkopie worden gekoppeld en zijn niet verwijderd." }
    Update-Restore
})
$btnRsOpen.add_Click({ Start-Process rstrui.exe })
$btnRsCfg.add_Click({ Start-Process SystemPropertiesProtection.exe })

# ---- Schijf wissen ----
$tWipe = New-Tab 'Schijf wissen'
$wipePanel = New-Object Windows.Forms.FlowLayoutPanel
$wipePanel.Dock = 'Fill'; $wipePanel.FlowDirection = 'TopDown'; $wipePanel.WrapContents = $false; $wipePanel.Padding = New-Object Windows.Forms.Padding(12)
$lblWipeInfo = New-Label ("Overschrijf vrije ruimte zodat eerder verwijderde bestanden niet meer te herstellen zijn, of wis een complete (niet-systeem) schijf.`n" +
    "Let op: bij SSD's is 'Vrije ruimte' minder zinvol; TRIM regelt dit meestal al. Hele schijf wissen is ONOMKEERBAAR.")
$lblWipeInfo.MaximumSize = New-Object Drawing.Size(860, 0)
$cmbWipe = New-Object Windows.Forms.ComboBox; $cmbWipe.DropDownStyle = 'DropDownList'; $cmbWipe.Width = 360
$rbFree = New-Object Windows.Forms.RadioButton; $rbFree.Text = 'Alleen vrije ruimte (cipher /w, 3 doorgangen: 0x00, 0xFF, willekeurig)'; $rbFree.AutoSize = $true; $rbFree.Checked = $true
$rbFull = New-Object Windows.Forms.RadioButton; $rbFull.Text = 'Hele schijf (volledig formatteren met nullen, kies aantal doorgangen)'; $rbFull.AutoSize = $true
$pnlPass = New-Object Windows.Forms.FlowLayoutPanel; $pnlPass.AutoSize = $true
$numPass = New-Object Windows.Forms.NumericUpDown; $numPass.Minimum = 1; $numPass.Maximum = 7; $numPass.Value = 1; $numPass.Width = 60
Add-Ctl $pnlPass @((New-Label 'Doorgangen (hele schijf):'), $numPass)
$btnWipe = New-Button 'Wissen starten' 160
$btnWipeRef = New-Button 'Stations vernieuwen' 160
$pnlWipeBtns = New-Object Windows.Forms.FlowLayoutPanel; $pnlWipeBtns.AutoSize = $true
Add-Ctl $pnlWipeBtns @($btnWipe, $btnWipeRef)
Add-Ctl $wipePanel @($lblWipeInfo, (New-Label 'Station:'), $cmbWipe, $rbFree, $rbFull, $pnlPass, $pnlWipeBtns)
Add-Ctl $tWipe @($wipePanel)
$script:WipeDrives = @()
function Update-WipeDrives {
    $cmbWipe.Items.Clear()
    $script:WipeDrives = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and ($_.DriveType -eq 'Fixed' -or $_.DriveType -eq 'Removable') })
    foreach ($d in $script:WipeDrives) {
        $lbl = $d.VolumeLabel; if (-not $lbl) { $lbl = 'Lokaal station' }
        [void]$cmbWipe.Items.Add(("{0} {1} - {2} vrij van {3}" -f $d.Name, $lbl, (Format-Size $d.AvailableFreeSpace), (Format-Size $d.TotalSize)))
    }
    if ($cmbWipe.Items.Count -gt 0) { $cmbWipe.SelectedIndex = 0 }
}
$btnWipeRef.add_Click({ Update-WipeDrives })
$btnWipe.add_Click({
    if ($cmbWipe.SelectedIndex -lt 0) { return }
    $d = $script:WipeDrives[$cmbWipe.SelectedIndex]
    $letter = $d.Name.Substring(0, 1)
    if ($rbFree.Checked) {
        if (-not (Confirm-Action "Vrije ruimte op $($d.Name) overschrijven? Dit kan lang duren. Bestaande bestanden blijven intact.")) { return }
        Start-Process cmd.exe -ArgumentList "/k cipher /w:$($letter):\"
        Write-Log "Vrije ruimte wissen gestart op $($d.Name)"
    } else {
        $sys = $env:SystemDrive.Substring(0, 1)
        if ($letter -eq $sys) { Show-Warn 'Het Windows-station kan niet volledig worden gewist.'; return }
        $typed = [Microsoft.VisualBasic.Interaction]::InputBox("ALLE GEGEVENS op station $($letter): worden onherroepelijk vernietigd.`n`nTyp de stationsletter ($letter) ter bevestiging:", $script:AppName, '')
        if ($typed.Trim().ToUpper() -ne $letter.ToUpper()) { Show-Info 'Geannuleerd.'; return }
        $n = [int]$numPass.Value
        $cmd = "for(`$i=1;`$i -le $n;`$i++){ Write-Host ('Doorgang {0} van $n - station $($letter): wordt volledig overschreven...' -f `$i); Format-Volume -DriveLetter $letter -FileSystem NTFS -Full -Force -NewFileSystemLabel 'Gewist' | Out-Null }; Write-Host 'Klaar.'; Read-Host 'Druk op Enter om te sluiten'"
        Start-EncodedPowerShell $cmd $false
        Write-Log "Hele schijf wissen gestart op $($letter): ($n doorgangen)"
    }
})

Add-Ctl $toolTabs @($tProg, $tUpd, $tDrv, $tStart, $tCtx, $tExt, $tDisk, $tDup, $tRest, $tWipe)

# Gegevens pas laden wanneer een sub-tab voor het eerst wordt geopend
$script:Loaded = @{}
$toolTabs.add_SelectedIndexChanged({
    $t = $toolTabs.SelectedTab
    if ($script:Loaded[$t.Text]) { return }
    $script:Loaded[$t.Text] = $true
    switch ($t.Text) {
        "Programma's verwijderen" { Update-Programs }
        'Opstarten'               { Update-Startup }
        'Contextmenu'             { Update-Context }
        'Browser-extensies'       { Update-Extensions }
        'Systeemherstel'          { Update-Restore }
        'Schijf wissen'           { Update-WipeDrives }
    }
})
$tabs.add_SelectedIndexChanged({
    if ($tabs.SelectedTab -eq $tabTools -and -not $script:Loaded["Programma's verwijderen"]) {
        $script:Loaded["Programma's verwijderen"] = $true; Update-Programs
    }
})

# ---------------------------------------------------------------------
#  Tab: Opties
# ---------------------------------------------------------------------
$tabOpt = New-Tab 'Opties'
$optPanel = New-Object Windows.Forms.FlowLayoutPanel
$optPanel.Dock = 'Fill'; $optPanel.FlowDirection = 'TopDown'; $optPanel.WrapContents = $false; $optPanel.Padding = New-Object Windows.Forms.Padding(12); $optPanel.AutoScroll = $true
$chkAge = New-Check 'Tijdelijke Windows-bestanden alleen verwijderen als ze ouder zijn dan 24 uur (aanbevolen)' ([bool]$script:Opt.AgeFilter)
$chkSecure = New-Check 'Veilig verwijderen: bestanden eerst overschrijven met nullen (trager)' ([bool]$script:Opt.Secure)
$chkRP = New-Check 'Systeemherstelpunt maken voordat registerproblemen worden opgelost' ([bool]$script:Opt.RestorePointBeforeReg)
$chkAuto = New-Check 'Geopende browsers/apps automatisch sluiten bij opschonen (zonder te vragen)' ([bool]$script:Opt.AutoClose)
$lblExcl = New-Label 'Uitsluitingen (deze mappen/bestanden worden nooit opgeschoond):'
$lblExcl.Margin = New-Object Windows.Forms.Padding(3, 18, 3, 3)
$lbExcl = New-Object Windows.Forms.ListBox; $lbExcl.Width = 640; $lbExcl.Height = 160
foreach ($e in $script:Opt.Exclusions) { [void]$lbExcl.Items.Add($e) }
$pnlExcl = New-Object Windows.Forms.FlowLayoutPanel; $pnlExcl.AutoSize = $true
$btnExAdd = New-Button 'Map toevoegen...' 130
$btnExFile = New-Button 'Bestand toevoegen...' 140
$btnExRem = New-Button 'Verwijderen' 100
Add-Ctl $pnlExcl @($btnExAdd, $btnExFile, $btnExRem)
$pnlMisc = New-Object Windows.Forms.FlowLayoutPanel; $pnlMisc.AutoSize = $true; $pnlMisc.Margin = New-Object Windows.Forms.Padding(0, 18, 0, 0)
$btnLog = New-Button 'Logboek openen' 130
$btnBk = New-Button 'Back-upmap openen' 140
Add-Ctl $pnlMisc @($btnLog, $btnBk)
$lblAbout = New-Label ("Sucking Simone $($script:AppVersion) - geen account, geen licentie, geen telemetrie, geen advertenties.`n" +
    "Instellingen: $($script:SettingsFile)")
$lblAbout.ForeColor = [Drawing.Color]::DimGray; $lblAbout.Margin = New-Object Windows.Forms.Padding(3, 18, 3, 3)
Add-Ctl $optPanel @($chkAge, $chkSecure, $chkRP, $chkAuto, $lblExcl, $lbExcl, $pnlExcl, $pnlMisc, $lblAbout)
Add-Ctl $tabOpt @($optPanel)

function Sync-Options {
    $script:Opt.AgeFilter = $chkAge.Checked
    $script:Opt.Secure = $chkSecure.Checked
    $script:Opt.RestorePointBeforeReg = $chkRP.Checked
    $script:Opt.AutoClose = $chkAuto.Checked
    $script:Opt.Exclusions = @($lbExcl.Items | ForEach-Object { [string]$_ })
}
foreach ($c in @($chkAge, $chkSecure, $chkRP, $chkAuto)) { $c.add_CheckedChanged({ Sync-Options }) }
$btnExAdd.add_Click({ $dlg = New-Object Windows.Forms.FolderBrowserDialog; if ($dlg.ShowDialog() -eq 'OK') { [void]$lbExcl.Items.Add($dlg.SelectedPath); Sync-Options } })
$btnExFile.add_Click({ $dlg = New-Object Windows.Forms.OpenFileDialog; if ($dlg.ShowDialog() -eq 'OK') { [void]$lbExcl.Items.Add($dlg.FileName); Sync-Options } })
$btnExRem.add_Click({ if ($lbExcl.SelectedIndex -ge 0) { $lbExcl.Items.RemoveAt($lbExcl.SelectedIndex); Sync-Options } })
$btnLog.add_Click({ if (-not (Test-Path -LiteralPath $script:LogFile)) { Write-Log 'Logboek aangemaakt' }; Start-Process notepad.exe "`"$($script:LogFile)`"" })
$btnBk.add_Click({ Open-InExplorer $script:BackupDir })

# ---------------------------------------------------------------------
#  Overzicht: snelle controle
# ---------------------------------------------------------------------
$btnHealth.add_Click({
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    $lines = New-Object System.Collections.ArrayList
    Set-Status 'Rommel meten...'
    $junk = Invoke-CleanRun -Analyze $true -Quiet $true
    [void]$lines.Add(("Rommel (geselecteerde onderdelen):   {0}" -f (Format-Size $junk)))
    Set-Status "Opstartprogramma's tellen..."
    $st = @(Get-StartupEntries)
    $on = @($st | Where-Object { $_.Enabled -and $_.Kind -ne 'Task' }).Count
    [void]$lines.Add(("Opstartprogramma's ingeschakeld:   {0}  (plus {1} geplande taken van derden)" -f $on, @($st | Where-Object { $_.Kind -eq 'Task' -and $_.Enabled }).Count))
    foreach ($d in @([IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and $_.DriveType -eq 'Fixed' })) {
        $tot = [double]$d.TotalSize; if ($tot -le 0) { $tot = 1.0 }
        $pct = [int][Math]::Round(100.0 * [double]$d.AvailableFreeSpace / $tot)
        $warn = ''; if ($pct -lt 10) { $warn = '  <- weinig ruimte!' }
        [void]$lines.Add(("Station {0}  {1} vrij van {2} ({3}%){4}" -f $d.Name, (Format-Size $d.AvailableFreeSpace), (Format-Size $d.TotalSize), $pct, $warn))
    }
    try {
        $rp = Get-RestorePointList
        if ($rp.Count -gt 0) { [void]$lines.Add(("Laatste herstelpunt:   {0}" -f (($rp | Sort-Object Time -Descending | Select-Object -First 1).Time.ToString('dd-MM-yyyy HH:mm')))) }
        else { [void]$lines.Add('Laatste herstelpunt:   geen gevonden') }
    } catch { }
    Set-Status 'Software-updates zoeken (winget)...'
    $u = Get-WingetUpgrades
    if ($null -eq $u) { [void]$lines.Add('Software-updates:   winget niet beschikbaar') }
    else {
        [void]$lines.Add(("Software-updates beschikbaar:   {0}" -f $u.Count))
        $lvUpd.BeginUpdate(); $lvUpd.Items.Clear()
        foreach ($x in $u) { $li = New-LVItem @($x.Name, $x.Id, $x.Version, $x.Available, $x.Source); $li.Tag = $x; $li.Checked = $true; [void]$lvUpd.Items.Add($li) }
        $lvUpd.EndUpdate()
    }
    $lblHealth.Text = ($lines -join "`n")
    $btnHomeClean.Enabled = ($junk -gt 0)
    $form.Cursor = [Windows.Forms.Cursors]::Default
    Set-Status 'Snelle controle voltooid'
})
$btnHomeClean.add_Click({
    $tabs.SelectedTab = $tabClean
    [void](Invoke-CleanRun -Analyze $false)
})

# ---------------------------------------------------------------------
#  Samenstellen en starten
# ---------------------------------------------------------------------
Add-Ctl $tabs @($tabHome, $tabClean, $tabReg, $tabTools, $tabOpt)
Add-Ctl $form @($tabs, $statusStrip)
$tabs.BringToFront()

Initialize-CleanTree

$form.add_FormClosing({
    $script:CancelWalk = $true
    Sync-Options
    $script:Opt.Selected = @(Get-CheckedCleanItems | ForEach-Object { $_.Key })
    Save-Settings
})

[void]$form.ShowDialog()
$form.Dispose()
