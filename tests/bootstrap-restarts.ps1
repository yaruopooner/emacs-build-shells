# -*- mode: powershell; coding: utf-8-dos -*-

# Offline host restart protocol tests. Extract only function declarations: no bootstrap side effects.
$ErrorActionPreference='Stop'

# スクリプト共有変数：参照時はスコープ省略、代入・更新時は明示する。
$script:sRepo = $null
$script:sTokens = $null
$script:sErrors = $null
$script:sAst = $null
$script:sName = $null
$script:sFn = $null
$script:sInstall = $null
$script:sStatusFile = $null
$script:sRunId = $null
$script:sUtf8 = $null
$script:sWorkerExit = $null
$script:sUpdateCalls = $null
$script:sScenario = $null
$script:sConfig = $null
$script:sRejected = $null

$script:sRepo=Split-Path $PSScriptRoot -Parent
$script:sTokens=$null; $script:sErrors=$null
$script:sAst=[Management.Automation.Language.Parser]::ParseFile( (Join-Path $sRepo 'install-msys2.ps1'),[ref]$script:sTokens,[ref]$script:sErrors )

foreach ( $script:sName in @('Invoke-Updates','Read-State') )
{
    $script:sFn=$sAst.Find( { param( $n ) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $sName },$true )

    Invoke-Expression $sFn.Extent.Text
}


function Log( $message )
{
}


$script:sInstall=Join-Path $sRepo ('.work/restart-test/' + [Guid]::NewGuid().ToString( 'N' ))

[IO.Directory]::CreateDirectory( (Join-Path $sInstall 'var/log') ) | Out-Null
$script:sStatusFile=Join-Path $sInstall 'status'
$script:sRunId='test-run'
$script:sUtf8=[Text.UTF8Encoding]::new( $false )


function Run-Worker( $stage )
{
    $script:sWorkerExit=0

    if ( $stage -eq 'update' )
    {
        $script:sUpdateCalls++
        if ( $sScenario -in @('restart','limit','crash') )
        {
            [IO.File]::WriteAllText( $sStatusFile,"$sRunId`nupdate-running`n",$sUtf8 )
            $script:sWorkerExit=137
            $core='[PACMAN] starting core system upgrade'

            if ( $sScenario -ne 'crash' )
            {
                $core+="`n[ALPM] upgraded msys2-runtime (old -> new)`n[ALPM] transaction completed"
            }

            [IO.File]::AppendAllText( (Join-Path $sInstall 'var/log/pacman.log'),$core+"`n",$sUtf8 )
            if ( $sScenario -eq 'restart' )
            {
                $script:sScenario='normal'
            }
        }
        else
        {
            [IO.File]::WriteAllText( $sStatusFile,"$sRunId`nupdate-returned`n",$sUtf8 )
        }
    }
    else
    {
        [IO.File]::WriteAllText( $sStatusFile,"$sRunId`nfull-update-completed`n",$sUtf8 )
    }
}


$script:sConfig=@{
    MSYS2_UPDATE_MAX_RESTARTS=4
}
$script:sScenario='normal'; $script:sUpdateCalls=0

if ( (Invoke-Updates) -ne 0 -or $sUpdateCalls -ne 1 )
{
    throw 'No-update path failed'
}
$script:sScenario='restart'; $script:sUpdateCalls=0

if ( (Invoke-Updates) -ne 1 -or $sUpdateCalls -ne 2 )
{
    throw 'Core restart path failed'
}
$script:sScenario='limit'; $script:sUpdateCalls=0; $script:sRejected=$false

try
{
    Invoke-Updates | Out-Null
}
catch
{
    $script:sRejected=$_.Exception.Message -match 'restart limit'
}
if ( !$sRejected -or $sUpdateCalls -ne 5 )
{
    throw 'Restart limit not enforced'
}
$script:sScenario='crash'; $script:sUpdateCalls=0; $script:sRejected=$false

try
{
    Invoke-Updates | Out-Null
}
catch
{
    $script:sRejected=$_.Exception.Message -match 'Unexpected update termination'
}
if ( !$sRejected )
{
    throw 'Uncommitted update treated as restart'
}
[IO.File]::WriteAllText( $sStatusFile,"old-run`nvalidated`n",$sUtf8 )
$script:sRejected=$false

try
{
    Read-State | Out-Null
}
catch
{
    $script:sRejected=$true
}
if ( !$sRejected )
{
    throw 'Stale state accepted'
}
Write-Host 'PASS: no-update, core restart, restart limit, uncommitted termination, stale state'
