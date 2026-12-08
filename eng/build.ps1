<#
.SYNOPSIS
    Builds and publishes the projects
.DESCRIPTION
    Builds and publishes the projects under artifacts\. Provides control over what TargetFramework to build against,
    which build engine to use (dotnet vs. MSBuild), and what architecture (x86, x64) to build. 
.PARAMETER Platform 
    The Platform architecture to build. 
    Valid values are AnyCPU, 'Any CPU', x86, Win32, x64, amd64, and ARM64. 
    
    The default is $env:PROCESSOR_ARCHITECTURE, i.e., the architecture of the current
    OS. 
    
    amd64 is equivalent to x64 
    Win32 is equivalent to x86 
    'Any CPU' is equivalent to AnyCPU 
    AnyCPU builds without an explicit PlatformTarget, and publishes for the RuntimeIdentifier of the current OS. 
.PARAMETER Configuration 
    The build configuration
    
    Valid values are Debug, Release
    The default is Debug   
.PARAMETER TargetFramework
    The TargetFramework to build for. 
    
    This will always default to the most recent released version of .NET Core that supports WPF. 
    You can identify this by loking at global.json sdk.version property, or <TargetFramework> property 
    in project files im this repo. 
    
    Alternative TargetFramework can be supplied to build. Currently, net8.0-windows, net9.0-windows and net10.0-windows are supported.
.PARAMETER DryRun 
    When this switch is specified, the build is simulated, but the actual build is not run. 
.PARAMETER UseMsBuild 
    When this switch is specified, MSBuild is used as the build engine instead of dotnet.exe. 
    This requires that VS2022 be installed and avaialble on the local machine. 
    
    Some projects in this repo can be built only using MSBuild. 
.PARAMETER SdkVersionOverride
    Supply an SDK version to override global.json to use for building the samples
.PARAMETER AdditionalNuGetFeeds
    Supply Additonal NuGet feeds that may be required to build the samples. This is only
    used when $SdkVersionOverride is specified, and the SDK is as-yet unreleased and requires
    private NuGet feeds. 
.EXAMPLE
    build.ps1
    Builds the repo 
.EXAMPLE 
    build.ps1 -TargetFramework net10.0-windows -UseMsBuild
    
    Builds the repo using MSBuild for net10.0-windows TFM 
.EXAMPLE 
    build.ps1 -UseMsBuild -Platform x86 -Configuration Release
    
    Builds the repo using MSBuild for x86 platform & Release configuration
#>
[CmdletBinding(PositionalBinding=$false)]
param(
  [Parameter(HelpMessage='Platform')]
  [ValidateSet('x86', 'x64', 'amd64', 'AnyCPU', 'Any CPU', 'Win32', 'ARM64', IgnoreCase=$true)]
  $Platform=$env:PROCESSOR_ARCHITECTURE, 

  [string] [Alias('c')]
  [Parameter(HelpMessage='Build Configuration')]
  [ValidateSet('Debug', 'Release', IgnoreCase=$true)]
  $Configuration='Debug',

  [string] [Alias('f')]
  [Parameter(HelpMessage='TargetFramework to match from global.json/altsdk section for an alternate SDK version')]
  [ValidateSet('', $null, 'net8.0-windows', 'net9.0-windows', 'net10.0-windows', IgnoreCase=$true)]
  $TargetFramework='', 

  [switch]
  [Parameter(HelpMessage='Do not actually build - DryRun mode')]
  $DryRun,

  [Parameter(HelpMessage='Use MSBuild instead of dotnet.exe')]
  [switch]
  $UseMsBuild,

  [string]
  [Parameter(HelpMessage='SDK Override Version')]
  $SdkVersionOverride = $null,

  [string[]]
  [Parameter(HelpMessage='Additional NuGet Feeds for Overridden SDK Version')]
  $AdditionalNuGetFeeds = $null
)

. (Join-Path $PSScriptRoot 'common.ps1')

Function Fixup-Platform{
  param(
      [string] [Alias('a')]
      [Parameter(HelpMessage='Platform')]
      [ValidateSet('x86', 'x64', 'amd64', 'AnyCPU', 'Any CPU', 'Win32', 'ARM64', IgnoreCase=$true)]
      $Platform
  )

  if ($Platform -ieq 'amd64') {
    return 'x64'
  }

  if ($Platform -ieq 'Win32') {
    return 'x86'
  }

  if ($Platform -ieq 'Any CPU') {
    return 'AnyCPU'
  }

  return $Platform
}

Function Get-HostRID {
   switch ($env:PROCESSOR_ARCHITECTURE) {
    'ARM64' {'win-arm64'}
    'x86'   {'win-x86'}
    default {'win-x64'}
   }
}

Function Identify-RID {
   param(
    [ValidateSet('x86', 'x64', 'AnyCPU', 'ARM64', IgnoreCase=$true)]
    [string]$Platform
   )

   switch($Platform) 
   {
    'x86'    {'win-x86'}
    'x64'    {'win-x64'}
    'ARM64'  {'win-arm64'}
    'AnyCPU' {Get-HostRID}
   }
}

Function Start-VsDevCmd {
    $VsWhere = Get-VsWhere
    if (-not $VsWhere) {
        Write-Error "vswhere is required to locate Visual Studio for -UseMsBuild" -ErrorAction Stop
    }
    $installationPath = & $VsWhere -prerelease -latest -property installationPath
    if ($installationPath -and (test-path "$installationPath\Common7\Tools\vsdevcmd.bat")) {
        & "${env:COMSPEC}" /s /c "`"$installationPath\Common7\Tools\vsdevcmd.bat`" -no_logo && set" | foreach-object {
            $name, $value = $_ -split '=', 2
            Write-Verbose "Setting env:$name=$value"
            if ($name -and $value) {
                set-content env:\"$name" "$value"
            }
        }
    }
}

Function Get-LogFile {
    param(
        [bool]$UseMsBuild,
        [string]$SolutionFile,
        [string]$ArtifactsDir
    )

    $prefix = if ($UseMsBuild) { 'msbuild' } else { 'dotnet' } 
    $sln = [System.IO.Path]::GetFileNameWithoutExtension($SolutionFile)

    return Join-Path $ArtifactsDir ("$sln.${prefix}_build.binlog")
}

Function Get-BuildArgs {
    [CmdletBinding(PositionalBinding=$false)]
    param(
        [Parameter(Mandatory=$true)]
        [string]$LogFile,
        [Parameter(Mandatory=$true)]
        [string]$Platform,
        [Parameter(Mandatory=$true)]
        [string]$Configuration,
        [Parameter(Mandatory=$true)]
        [string]$PublishDir,
        [Parameter(Mandatory=$true)]
        [string]$RuntimeIdentifier,
        [Parameter(Mandatory=$true)]
        [string]$TargetFramework,
        [switch]$UseMsBuild
    )

    # The solution's platform is named 'Any CPU' (with a space)
    $SlnPlatform = if ($Platform -ieq 'AnyCPU') { '"Any CPU"' } else { $Platform }

    $BuildArgs = "--% /bl:$LogFile /p:Configuration=$Configuration /p:Platform=$SlnPlatform /p:LangVersion=latest /p:PublishDir=$PublishDir /p:UseCommonOutputDirectory=true /p:TargetFramework=$TargetFramework /p:RuntimeIdentifier=$RuntimeIdentifier /clp:Summary;Verbosity=quiet /nr:false"

    if ($UseMsBuild) {
        # msbuild does not restore implicitly in publish; dotnet publish does
        $BuildArgs += " /m /restore /t:publish"
    }

    return $BuildArgs
}
###################### Start of main script #########################

# Downloads (vswhere, dotnet-install) require min TLS 1.2 on Windows PowerShell 5.1
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

if ($psISE) {
    $Eng =  (Get-Item (Split-Path $psISE.CurrentFile.FullPath -Parent)).FullName
} else {
    $Eng =  (Get-Item $PSScriptRoot).FullName
}

if ($UseMsBuild) {
    Start-VsDevCmd
}

$Platform = Fixup-Platform $Platform
$RepoRoot = (Get-Item $Eng).Parent.FullName
$GlobalJson = Join-Path $RepoRoot 'global.json' 
$NuGetConfig = Join-Path $RepoRoot 'NuGet.config'
$DotNetToolsDirectory = Join-Path $RepoRoot '.dotnet' 
$DotNet = Join-Path $DotNetToolsDirectory 'dotnet.exe'
$Solution = Join-Path $RepoRoot 'WPFSamples.sln'
$MsBuildOnlySolution = Join-Path $RepoRoot 'WPFSamples.msbuild.sln'

$EnsureGlobalJsonSdk = Join-Path $Eng 'EnsureGlobalJsonSdk.ps1'

if ([string]::IsNullOrEmpty($TargetFramework)) {
    if (-not $SdkVersionOverride) {
        $json = (Get-Content $GlobalJson | ConvertFrom-Json)
        $TargetFramework = Get-Tfm $json.sdk.version
    } else {
        $TargetFramework = Get-Tfm $SdkVersionOverride
    }

    if (-not $TargetFramework) {
        Write-Error "TargetFramework could not be identified" -ErrorAction Stop
    }

    Write-Verbose "TargetFramework identified: $TargetFramework"
}

$Artifacts = Join-path (Join-path (Join-Path (Join-Path $RepoRoot 'artifacts') $Configuration) $TargetFramework) $Platform
$PublishDir = Join-Path $Artifacts 'publish'
$ArtifactsTemp = Join-Path $Artifacts 'Temp' 
$RuntimeIdentifier = Identify-RID $Platform

New-Item -ItemType Directory -Path $Artifacts -Force | Out-Null
New-Item -ItemType Directory -Path $ArtifactsTemp -Force | Out-Null
New-Item -ItemType Directory -Path $PublishDir -Force | Out-Null

<# Save Global.json file #>
Copy-Item $GlobalJson -Destination (join-path $ArtifactsTemp 'global.json') -Force

if ($AdditionalNuGetFeeds) {
    # Save NuGet.config also 
    Copy-Item $NuGetConfig -Destination (join-path $ArtifactsTemp 'Nuget.config') -Force
}

Try {
    # Dot-sourced scripts (dotnet-install.ps1 has its own -DryRun) can overwrite $DryRun
    $IsDryRun = [bool]$DryRun

    <# Run in local scope to inherit updates to $env:PATH #>
    . $EnsureGlobalJsonSdk -g $GlobalJson -i $DotNetToolsDirectory -a $env:PROCESSOR_ARCHITECTURE -f $TargetFramework -AdditionalNuGetFeeds $AdditionalNuGetFeeds -SdkVersionOverride $SdkVersionOverride
    if (-not (Test-Path $DotNet)) {
        Write-Error "$DotNet not found - exiting"
        exit
    }

    Set-Location $RepoRoot 

    $LogFiles = @()
    $BuildCommands = @()

    $Tool = if ($UseMsBuild) { 'msbuild' } else { "$DotNet publish" }
    $Solutions = if ($UseMsBuild) { @($Solution, $MsBuildOnlySolution) } else { @($Solution) }

    foreach ($Sln in $Solutions) {
        $LogFile = Get-LogFile -UseMsBuild $UseMsBuild -SolutionFile $Sln -ArtifactsDir $Artifacts
        $LogFiles += $LogFile

        $BuildArgs = Get-BuildArgs -LogFile $LogFile -Platform $Platform -Configuration $Configuration -PublishDir $PublishDir -RuntimeIdentifier $RuntimeIdentifier -TargetFramework $TargetFramework -UseMsBuild:$UseMsBuild
        $BuildCmd = "$Tool $BuildArgs $Sln"
        Write-Verbose $BuildCmd
        $BuildCommands += $BuildCmd
        if (-not $IsDryRun) {
            Invoke-Expression $BuildCmd
        }
    }
    Write-Host "Build Commands:"
    $BuildCommands.ForEach({
        Write-Host ("`t" + $_)
    })
    Write-Host ""
    
    Write-Host "Build Logs:"
    $LogFiles.ForEach({
        Write-Host ("`t" + $_)
    })
}
Finally {
    <# restore global.json #>
    Copy-Item (Join-Path $ArtifactsTemp 'global.json') $GlobalJson -Force

    if ($AdditionalNuGetFeeds) {
        # Also restore NuGet.config
        Copy-Item (Join-Path $ArtifactsTemp 'NuGet.config') $NuGetConfig -Force
    }
}
