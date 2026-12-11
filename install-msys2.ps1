# -*- mode: powershell; coding: utf-8-dos -*-

[CmdletBinding()]
param(
    [string]$ConfigFile = 'config/msys2.conf',
    [string]$WorkRoot,
    [ValidateSet('PowerShell','Cygwin')][string]$EntryPoint = 'PowerShell',
    [switch]$ValidateConfig,
    [ref]$InstallDirResult,
    [ref]$WorkRootResult,
    [switch]$Help
)

$script:sHelp = $Help
if ( $sHelp )
{
    Write-Output @'
Usage: .\install-msys2.ps1 [-ConfigFile FILE] [-WorkRoot DIR] [-ValidateConfig] [-Help]
Set up and validate the MSYS2 UCRT64 environment.

Options:
  -ConfigFile FILE    Read settings from FILE (default: config/msys2.conf).
  -WorkRoot DIR       Override WORK_ROOT from the configuration file.
  -ValidateConfig     Print the resolved configuration without setting up MSYS2.
  -Help               Show this help and exit.
  -EntryPoint NAME    Set the log label (PowerShell or Cygwin; default: PowerShell).
  -InstallDirResult   Internal [ref] output for the validated installation directory.
  -WorkRootResult     Internal [ref] output for the resolved work root.

Examples:
  .\install-msys2.ps1
  .\install-msys2.ps1 -ConfigFile 'config/local.conf' -WorkRoot '.work/custom work'
  .\install-msys2.ps1 -ValidateConfig
'@
    exit 0
}

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# スクリプト共有変数：参照時はスコープ省略、代入・更新時は明示する。
$script:sRepo = $null
$script:sEntryPoint = $EntryPoint
$script:sLogFile = $null
$script:sElapsedTime = [Diagnostics.Stopwatch]::StartNew()
$script:sInstall = $null
$script:sStatusFile = $null
$script:sRunId = $null
$script:sBash = $null
$script:sWorker = $null
$script:sUnixRepo = $null
$script:sUnixState = $null
$script:sWorkerExit = $null
$script:sConfig = $null
$script:sLock = $null
$script:sInstallLock = $null
$script:sSavedEnvironment = $null
$script:sOriginalConsoleOutputEncoding = $null
$script:sConfigFile = $ConfigFile
$script:sWorkRoot = $WorkRoot
$script:sUri = $null
$script:sWork = $null
$script:sCache = $null
$script:sValidateConfig = $ValidateConfig
$script:sInstallDirResult = $InstallDirResult
$script:sWorkRootResult = $WorkRootResult
$script:sInstallPrefix = $null
$script:sDir = $null
$script:sOld = $null
$script:sMarker = $null
$script:sArchive = $null
$script:sHash = $null
$script:sPartial = $null
$script:sStaging = $null
$script:sProcess = $null
$script:sExpanded = $null
$script:sRequired = $null
$script:sAncestor = $null
$script:sLinked = $null
$script:sCygpath = $null
$script:sName = $null
$script:sInputs = $null
$script:sRestarts = $null
$script:sMessage = $null

$script:sRepo = $PSScriptRoot


function Resolve-RepoPath( [string]$value )
{
    if ( [string]::IsNullOrWhiteSpace( $value ) )
    {
        throw 'Empty path'
    }

    if ( ![IO.Path]::IsPathRooted( $value ) )
    {
        $value = Join-Path $sRepo $value
    }

    return [IO.Path]::GetFullPath( $value )
}


function Read-Config( [string]$path )
{
    $values = @{
        WORK_ROOT='.work'
        MSYS2_ARCHIVE_URL='https://github.com/msys2/msys2-installer/releases/download/nightly-x86_64/msys2-base-x86_64-latest.sfx.exe'
        MSYS2_ARCHIVE_FILE='msys2-base-x86_64-latest.sfx.exe'
        MSYS2_ARCHIVE_SHA256=''
        MSYS2_ENVIRONMENT='UCRT64'
        MSYS2_UPDATE_MAX_RESTARTS='4'
    }
    $allowed = @($values.Keys) + @('MSYS2_INSTALL_DIR','DOWNLOAD_CACHE_DIR')
    $seen = @{}

    foreach ( $line in [IO.File]::ReadAllLines( $path ) )
    {
        if ( $line -match '^\s*(#|$)' )
        {
            continue
        }
        if ( $line -notmatch '^\s*([A-Z0-9_]+)=(.*)$' )
        {
            throw 'Invalid KEY=VALUE configuration line'
        }

        $key = $Matches[1]; $value = $Matches[2].Trim()

        if ( $allowed -cnotcontains $key )
        {
            throw "Unknown config key: $key"
        }
        if ( $seen.ContainsKey( $key ) )
        {
            throw "Duplicate config key: $key"
        }

        $seen[$key] = $true; $values[$key] = $value
    }

    return $values
}


function Log( [string]$message )
{
    $line = '{0} [{1}] {2}' -f [DateTime]::Now.ToString( 'o' ), $sEntryPoint, $message

    Write-Host $line
    if ( $sLogFile )
    {
        [IO.File]::AppendAllText( $sLogFile, $line + "`n", [Text.UTF8Encoding]::new( $false ) )
    }
}


function Assert-Idle
{
    $processes = @(Get-CimInstance Win32_Process -ErrorAction Stop | Where-Object {
        $_.ExecutablePath -and $_.ExecutablePath.StartsWith( $sInstallPrefix, [StringComparison]::OrdinalIgnoreCase )
    })

    if ( $processes.Count )
    {
        throw 'Other processes use this MSYS2 installation. Close them and retry.'
    }
}


function Read-State
{
    if ( !(Test-Path -LiteralPath $sStatusFile) )
    {
        throw 'Worker did not write its state'
    }

    $lines = [IO.File]::ReadAllLines( $sStatusFile )

    if ( $lines.Count -ne 2 -or $lines[0] -ne $sRunId )
    {
        throw 'Stale or invalid worker state'
    }

    return $lines[1]
}


function Run-Worker( [string]$stage )
{
    Assert-Idle
    Remove-Item -LiteralPath $sStatusFile -Force -ErrorAction SilentlyContinue

    # Direct native invocation avoids command-string evaluation and detached terminals.
    $previous_preference = $ErrorActionPreference
    $previous_output_encoding = [Console]::OutputEncoding
    $ErrorActionPreference = 'Continue' # Windows PowerShell wraps native stderr in ErrorRecord.

    try
    {
        # Native stdout/stderr from MSYS2 use UTF-8, regardless of the Windows code page.
        [Console]::OutputEncoding = [Text.UTF8Encoding]::new( $false )

        Log "Stage: $stage"
        & $sBash --login $sWorker $stage $sUnixRepo $sUnixState $sRunId 2>&1 | ForEach-Object {
            # Do not persist raw URLs (including possible proxy credentials).
            $safe = ([string]$_) -replace '(?i)https?://\S+', '[URL]'

            Log $safe
        }
        $script:sWorkerExit = $LASTEXITCODE
    }
    finally
    {
        [Console]::OutputEncoding = $previous_output_encoding
        $ErrorActionPreference = $previous_preference
    }

    # pacman's taskkill may outlive the parent Bash for a short time.
    $deadline = [DateTime]::UtcNow.AddSeconds( 10 )

    do
    {
        try
        {
            Assert-Idle; break
        }
        catch
        {
            if ( [DateTime]::UtcNow -ge $deadline )
            {
                throw
            }

            Start-Sleep -Milliseconds 200
        }
    } while ( $true )

    Log "Stage result: $stage exit=$sWorkerExit"
}


function Invoke-Updates
{
    $restarts = 0; $passes = 0

    while ( $true )
    {
        if ( ++$passes -gt 12 )
        {
            throw 'Update did not converge after 12 passes'
        }

        $pacman_log = Join-Path $sInstall 'var/log/pacman.log'
        $before = if ( Test-Path -LiteralPath $pacman_log )
        {
            @([IO.File]::ReadAllLines( $pacman_log )).Count
        }
        else
        {
            0
        }

        Run-Worker update
        $state = Read-State

        if ( $state -eq 'update-running' )
        {
            $tail = @([IO.File]::ReadAllLines( $pacman_log ) | Select-Object -Skip $before)
            $text = $tail -join "`n"

            # Only a committed core transaction qualifies as expected shell termination.
            if ( $text -notmatch '\[PACMAN\] starting core system upgrade' -or
                $text -notmatch '\[ALPM\] transaction completed' -or
                $text -notmatch '\[ALPM\] upgraded (bash|filesystem|mintty|msys2-runtime[^ ]*|pacman|pacman-mirrors) ' )
            {
                throw 'Unexpected update termination; inspect logs'
            }
            if ( ++$restarts -gt [int]$sConfig.MSYS2_UPDATE_MAX_RESTARTS )
            {
                throw 'Core update restart limit exceeded'
            }

            Log "Core update completed; restarting ($restarts)"
            continue
        }

        if ( $sWorkerExit -ne 0 -or $state -ne 'update-returned' )
        {
            throw 'Full update failed'
        }

        Run-Worker verify-update
        if ( $sWorkerExit -ne 0 )
        {
            throw 'Update verification failed'
        }

        if ( (Read-State) -eq 'full-update-completed' )
        {
            break
        }
    }

    return $restarts
}


$script:sLogFile = $null
$script:sLock = $null
$script:sInstallLock = $null
$script:sSavedEnvironment = @{}
$script:sOriginalConsoleOutputEncoding = [Console]::OutputEncoding

try
{
    # Set this before the first console write and before native path conversion too.
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new( $false )
    $script:sConfig = Read-Config (Resolve-RepoPath $sConfigFile)

    if ( $PSBoundParameters.ContainsKey( 'WorkRoot' ) )
    {
        $script:sConfig.WORK_ROOT = $sWorkRoot
    }
    if ( $sConfig.MSYS2_ENVIRONMENT -cne 'UCRT64' )
    {
        throw 'Only UCRT64 is supported'
    }
    if ( $sConfig.MSYS2_UPDATE_MAX_RESTARTS -notmatch '^[0-9]+$' -or [long]$sConfig.MSYS2_UPDATE_MAX_RESTARTS -gt 100 )
    {
        throw 'Restart limit must be 0..100'
    }
    if ( $sConfig.MSYS2_ARCHIVE_SHA256 -and $sConfig.MSYS2_ARCHIVE_SHA256 -notmatch '^[a-fA-F0-9]{64}$' )
    {
        throw 'Invalid SHA-256'
    }
    $script:sUri = [Uri]$sConfig.MSYS2_ARCHIVE_URL

    if ( !$sUri.IsAbsoluteUri -or $sUri.Scheme -ne 'https' -or $sUri.UserInfo -or $sUri.Query -or $sUri.Fragment )
    {
        throw 'Archive URL must be HTTPS without credentials, query or fragment'
    }
    if ( $sConfig.MSYS2_ARCHIVE_FILE -notmatch '^[a-zA-Z0-9][a-zA-Z0-9._-]*\.sfx\.exe$' )
    {
        throw 'Archive filename must be a simple .sfx.exe filename'
    }
    $script:sWork = Resolve-RepoPath $sConfig.WORK_ROOT
    $script:sInstall = if ( $sConfig.ContainsKey( 'MSYS2_INSTALL_DIR' ) )
    {
        Resolve-RepoPath $sConfig.MSYS2_INSTALL_DIR
    }
    else
    {
        Join-Path $sWork 'msys64'
    }
    $script:sCache = if ( $sConfig.ContainsKey( 'DOWNLOAD_CACHE_DIR' ) )
    {
        Resolve-RepoPath $sConfig.DOWNLOAD_CACHE_DIR
    }
    else
    {
        Join-Path $sWork 'downloads'
    }

    if ( $sWork -eq [IO.Path]::GetPathRoot( $sWork ) -or $sWork -eq $sRepo )
    {
        throw 'Work root must be a dedicated directory'
    }
    $script:sInstallPrefix = $sInstall.TrimEnd( '\' ) + '\'
    if ( $sInstall -eq [IO.Path]::GetPathRoot( $sInstall ) -or $sRepo.StartsWith( $sInstallPrefix, [StringComparison]::OrdinalIgnoreCase ) -or $sInstall -eq $sWork -or $sInstall -eq $sRepo -or $sCache -eq $sInstall -or $sWork.StartsWith( $sInstallPrefix, [StringComparison]::OrdinalIgnoreCase ) -or $sCache.StartsWith( $sInstallPrefix, [StringComparison]::OrdinalIgnoreCase ) )
    {
        throw 'Overlapping installation/work/cache paths'
    }
    if ( $sValidateConfig )
    {
        [pscustomobject]@{
            WorkRoot=$sWork
            InstallDir=$sInstall
            CacheDir=$sCache
            Environment=$sConfig.MSYS2_ENVIRONMENT
            MaxRestarts=[int]$sConfig.MSYS2_UPDATE_MAX_RESTARTS
        } | ConvertTo-Json -Compress
        exit 0
    }
    if ( ![Environment]::Is64BitOperatingSystem -or [Environment]::OSVersion.Version.Major -lt 10 )
    {
        throw '64-bit Windows 10 or newer required'
    }
    foreach ( $script:sDir in @($sWork,$sCache,(Join-Path $sWork 'state'),(Join-Path $sWork 'logs'),(Join-Path $sWork 'tmp')) )
    {
        [IO.Directory]::CreateDirectory( $sDir ) | Out-Null
    }
    $script:sLock = [IO.File]::Open( (Join-Path $sWork 'state/bootstrap.lock'), 'OpenOrCreate', 'ReadWrite', 'None' )
    $script:sRunId = [Guid]::NewGuid().ToString( 'N' )
    $script:sLogFile = Join-Path $sWork "logs/$sRunId.log"
    $script:sStatusFile = Join-Path $sWork "state/$sRunId.status"

    Log "Start run=$sRunId work=$sWork install=$sInstall environment=UCRT64"
    Log "Archive URL=$($sUri.AbsoluteUri) file=$($sConfig.MSYS2_ARCHIVE_FILE)"
    foreach ( $script:sOld in @('install-msys2.ps1.options','install-msys2.sh.options','build-shells/setup-msys2.options','build-shells/start.options') )
    {
        if ( Test-Path -LiteralPath (Join-Path $sRepo $sOld) )
        {
            Log "Legacy config ignored: $sOld; migrate to config/"
        }
    }
    # Lock the destination before it exists, including across different work roots.
    [IO.Directory]::CreateDirectory( (Split-Path $sInstall -Parent) ) | Out-Null
    $script:sInstallLock = [IO.File]::Open( ($sInstall + '.bootstrap.lock'), 'OpenOrCreate', 'ReadWrite', 'None' )
    $script:sMarker = Join-Path $sInstall '.emacs-build-shells-managed'

    if ( Test-Path -LiteralPath $sInstall )
    {
        if ( !(Test-Path -LiteralPath $sMarker) -or [IO.File]::ReadAllText( $sMarker ).Trim() -ne 'msys2-bootstrap-v1' )
        {
            throw 'Existing install directory is unmanaged; choose an empty destination'
        }
    }
    else
    {
        $script:sArchive = Join-Path $sCache $sConfig.MSYS2_ARCHIVE_FILE
        $script:sHash = $sConfig.MSYS2_ARCHIVE_SHA256

        if ( !$sHash -or !(Test-Path -LiteralPath $sArchive) )
        {
            $script:sPartial = Join-Path $sCache "$sRunId.part"
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

            Invoke-WebRequest -UseBasicParsing -Uri $sUri -OutFile $sPartial
            if ( $sHash -and (Get-FileHash -LiteralPath $sPartial -Algorithm SHA256).Hash -ne $sHash )
            {
                throw 'SHA-256 mismatch'
            }
            Move-Item -LiteralPath $sPartial -Destination $sArchive -Force
        }
        if ( $sHash )
        {
            if ( (Get-FileHash -LiteralPath $sArchive -Algorithm SHA256).Hash -ne $sHash )
            {
                throw 'SHA-256 mismatch'
            }
        }
        else
        {
            Log 'WARNING: SHA-256 not specified; archive integrity is not pinned'
        }
        $script:sStaging = Join-Path $sWork "tmp/$sRunId"

        [IO.Directory]::CreateDirectory( $sStaging ) | Out-Null
        Log "Extracting to $sStaging"
        $script:sProcess = Start-Process -FilePath $sArchive -ArgumentList @('-y',('-o"{0}"' -f $sStaging)) -Wait -PassThru -WindowStyle Hidden -RedirectStandardOutput (Join-Path $sStaging 'extract.stdout') -RedirectStandardError (Join-Path $sStaging 'extract.stderr')

        if ( $sProcess.ExitCode -ne 0 )
        {
            throw "SFX failed: $($sProcess.ExitCode)"
        }
        $script:sExpanded = Join-Path $sStaging 'msys64'

        foreach ( $script:sRequired in @('usr/bin/bash.exe','usr/bin/pacman.exe','usr/bin/cygpath.exe','etc/profile') )
        {
            if ( !(Test-Path -LiteralPath (Join-Path $sExpanded $sRequired)) )
            {
                throw "Invalid extracted archive: $sRequired"
            }
        }
        [IO.File]::WriteAllText( (Join-Path $sExpanded '.emacs-build-shells-managed'), 'msys2-bootstrap-v1' )
        [IO.Directory]::CreateDirectory( (Split-Path $sInstall -Parent) ) | Out-Null
        Move-Item -LiteralPath $sExpanded -Destination $sInstall
        # Only delete this run's verified staging folder, never an installation.
        if ( (Split-Path $sStaging -Parent) -ne (Join-Path $sWork 'tmp') )
        {
            throw 'Invalid staging cleanup path'
        }
        $script:sAncestor = Get-Item -LiteralPath $sStaging
        $script:sLinked = $false

        while ( $sAncestor )
        {
            if ( $sAncestor.Attributes -band [IO.FileAttributes]::ReparsePoint )
            {
                $script:sLinked = $true;
                break
            }
            $script:sAncestor = $sAncestor.Parent
        }
        if ( $sLinked )
        {
            Log 'Retaining staging directory: ancestor is a reparse point'
        }
        else
        {
            Remove-Item -LiteralPath $sStaging -Recurse -Force
        }
    }
    $script:sBash = Join-Path $sInstall 'usr/bin/bash.exe'
    $script:sCygpath = Join-Path $sInstall 'usr/bin/cygpath.exe'

    if ( !(Test-Path -LiteralPath $sBash) -or !(Test-Path -LiteralPath $sCygpath) )
    {
        throw 'Managed environment is incomplete'
    }
    foreach ( $script:sName in @('MSYSTEM','MSYS2_PATH_TYPE','CHERE_INVOKING','HOME','BASH_ENV','ENV','SHELLOPTS','BASHOPTS','CDPATH') )
    {
        $script:sSavedEnvironment[$script:sName] = [Environment]::GetEnvironmentVariable( $sName,'Process' )

        [Environment]::SetEnvironmentVariable( $sName,$null,'Process' )
    }
    $env:MSYSTEM='UCRT64'; $env:MSYS2_PATH_TYPE='strict'; $env:CHERE_INVOKING='1'
    # Freeze inputs for this run: Bash can otherwise read a changed file mid-update.
    $script:sInputs = Join-Path $sWork "state/$sRunId-input"

    foreach ( $script:sDir in @('build-shells','config') )
    {
        [IO.Directory]::CreateDirectory( (Join-Path $sInputs $sDir) ) | Out-Null
    }
    Copy-Item -LiteralPath (Join-Path $sRepo 'build-shells/setup-msys2.sh') -Destination (Join-Path $sInputs 'build-shells/setup-msys2.sh')
    Copy-Item -LiteralPath (Join-Path $sRepo 'config/msys2-packages.conf') -Destination (Join-Path $sInputs 'config/msys2-packages.conf')
    $script:sUnixRepo = & $sCygpath -u $sInputs

    if ( $LASTEXITCODE )
    {
        throw 'Repository path conversion failed'
    }
    $script:sUnixState = & $sCygpath -u $sStatusFile

    if ( $LASTEXITCODE )
    {
        throw 'State path conversion failed'
    }
    $script:sWorker = "$sUnixRepo/build-shells/setup-msys2.sh"

    Run-Worker initialize
    if ( $sWorkerExit -ne 0 -or (Read-State) -ne 'initialized' )
    {
        throw 'Initialization failed'
    }
    $script:sRestarts = Invoke-Updates

    Run-Worker packages
    if ( $sWorkerExit -ne 0 -or (Read-State) -ne 'packages-installed' )
    {
        throw 'Package installation failed'
    }
    Run-Worker validate
    if ( $sWorkerExit -ne 0 -or (Read-State) -ne 'validated' )
    {
        throw 'Environment validation failed'
    }
    Log "SUCCESS: UCRT64 ready; core restarts=$sRestarts. No Emacs sources acquired or build executed."
    if ( $null -ne $sInstallDirResult )
    {
        $sInstallDirResult.Value = $sInstall
    }
    if ( $null -ne $sWorkRootResult )
    {
        $sWorkRootResult.Value = $sWork
    }
}
catch
{
    # Avoid emitting exception text that can contain network/proxy credentials.
    $script:sMessage = ($_.Exception.Message -replace '(?i)https?://\S+', '[URL]')

    Log "FAILED: $sMessage"
    exit 1
}
finally
{
    [Console]::OutputEncoding = $sOriginalConsoleOutputEncoding

    foreach ( $script:sName in $sSavedEnvironment.Keys )
    {
        [Environment]::SetEnvironmentVariable( $sName,$sSavedEnvironment[$sName],'Process' )
    }
    if ( $sLock )
    {
        $sLock.Dispose()
    }
    if ( $sInstallLock )
    {
        $sInstallLock.Dispose()
    }
    if ( $sLogFile )
    {
        Log ( "Elapsed time: {0} s" -f [Math]::Floor( $sElapsedTime.Elapsed.TotalSeconds ) )
    }
}
