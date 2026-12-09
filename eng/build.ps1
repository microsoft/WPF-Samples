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
    
    When not specified (and no -SdkVersionOverride is given), TargetFramework is not overridden and each
    project builds for its own <TargetFramework>. Artifacts then go to artifacts\<Configuration>\<Platform>. 
    
    When specified, it is applied to every project and artifacts go to
    artifacts\<Configuration>\<TargetFramework>\<Platform>. Currently, net8.0-windows, net9.0-windows, net10.0-windows and net11.0-windows are supported.
.PARAMETER Project
    A solution (.sln/.slnx) or project (.csproj/.vbproj/.fsproj) file to build. Relative paths are
    resolved from the current directory. When no target is specified, WPFSamples.sln is built (plus
    WPFSamples.msbuild.sln with -UseMsBuild). 
.PARAMETER Accessibility
    Build WPFSamples.Accessibility.sln. Cannot be combined with -Project, -MsBuild or -Gallery.
.PARAMETER MsBuild
    Build WPFSamples.msbuild.sln, which can only be built with MSBuild (implies -UseMsBuild).
    Cannot be combined with -Project, -Accessibility or -Gallery.
.PARAMETER Gallery
    Build the WPF Gallery solution (Sample Applications\WPFGallery\WPFGallery.sln).
    Cannot be combined with -Project, -Accessibility or -MsBuild.
.PARAMETER Publish
    Publish the output to artifacts\...\publish. By default only a build is done. 
.PARAMETER Clean
    Delete the build outputs and exit without building. Removes everything under artifacts\ except
    artifacts\tools (downloaded build tools), and every bin and obj folder in the repo. The .dotnet SDK
    folder is left alone. With -DryRun, only lists what would be deleted. 
.PARAMETER DryRun 
    When this switch is specified, the build is simulated, but the actual build is not run. 
.PARAMETER UseMsBuild 
    When this switch is specified, MSBuild is used as the build engine instead of dotnet.exe. 
    This requires that VS2022 be installed and avaialble on the local machine. 
    
    Some projects in this repo can be built only using MSBuild. 
.PARAMETER ExtraArguments
    Any other arguments, such as /p:Name=Value, are passed unchanged to the dotnet or MSBuild command.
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
    build.ps1 -Project "Getting Started\WalkthroughFirstWPFApp\vb\ExpenseItIntro2.vbproj" -Publish
    
    Builds and publishes a single project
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
  [ValidateSet('', $null, 'net8.0-windows', 'net9.0-windows', 'net10.0-windows', 'net11.0-windows', IgnoreCase=$true)]
  $TargetFramework='', 

  [Parameter(Mandatory=$false, HelpMessage='A solution or project file to build instead of the default solution(s)')]
  [string]
  $Project = $null,

  [switch]
  [Parameter(HelpMessage='Build WPFSamples.Accessibility.sln')]
  $Accessibility,

  [switch]
  [Parameter(HelpMessage='Build WPFSamples.msbuild.sln (implies -UseMsBuild)')]
  $MsBuild,

  [switch]
  [Parameter(HelpMessage='Build the WPF Gallery solution')]
  $Gallery,

  [switch]
  [Parameter(HelpMessage='Publish the output to the artifacts folder')]
  $Publish,

  [switch]
  [Parameter(HelpMessage='Delete build outputs (artifacts except tools, bin, obj) and exit')]
  $Clean,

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
  $AdditionalNuGetFeeds = $null,

  [Parameter(ValueFromRemainingArguments=$true, HelpMessage='Any other arguments, e.g. /p:Name=Value, are passed to the build command as is')]
  [string[]]
  $ExtraArguments
)

. (Join-Path $PSScriptRoot 'common.ps1')

Function Fixup-Platform{
  param(
      [string] [Alias('a')]
      [Parameter(HelpMessage='Platform')]
      [ValidateSet('x86', 'x64', 'amd64', 'AnyCPU', 'Any CPU', 'Win32', 'ARM64', IgnoreCase=$true)]
      $Platform
  )
  switch ($Platform) {
    'amd64'   { 'x64' }
    'Win32'   { 'x86' }
    'Any CPU' { 'AnyCPU' }
    default   { $Platform }
  }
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

Function Get-LogFile {
    param(
        [bool]$UseMsBuild,
        [string]$SolutionFile,
        [string]$ArtifactsDir,
        [string]$Action = 'build'
    )

    $prefix = if ($UseMsBuild) { 'msbuild' } else { 'dotnet' } 
    $sln = [System.IO.Path]::GetFileNameWithoutExtension($SolutionFile)

    return Join-Path $ArtifactsDir ("$sln.${prefix}_$Action.binlog")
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
        [string]$TargetFramework,
        [Parameter(Mandatory=$true)]
        [string]$Action,
        [string[]]$ExtraArguments,
        [switch]$IsSolution,
        [switch]$UseMsBuild
    )

    # Solutions name the platform 'Any CPU' (with a space); projects use 'AnyCPU'
    $BuildPlatform = if ($IsSolution -and $Platform -ieq 'AnyCPU') { '"Any CPU"' } else { $Platform }

    # Only override TargetFramework when asked; otherwise each project uses its own
    $TfmArg = if ($TargetFramework) { " /p:TargetFramework=$TargetFramework" } else { '' }

    # the SDK rejects a RuntimeIdentifier on a solution-level build
    $RidArg = if ($IsSolution -and $Action -eq 'build') { '' } else { " /p:RuntimeIdentifier=$RuntimeIdentifier" }

    # Pass through anything unrecognized (e.g. /p:Name=Value), quoting values that contain spaces
    $ExtraArg = ''
    foreach ($Extra in $ExtraArguments) {
        $ExtraArg += if ($Extra -match '\s' -and $Extra -notmatch '^"') { " ""$Extra""" } else { " $Extra" }
    }

    $BuildArgs = "--% /bl:$LogFile /p:Configuration=$Configuration /p:Platform=$BuildPlatform /p:LangVersion=latest /p:PublishDir=$PublishDir /p:UseCommonOutputDirectory=true$TfmArg$RidArg /clp:Summary;Verbosity=quiet /nr:false$ExtraArg"

    if ($UseMsBuild) {
        # msbuild needs an explicit restore; the dotnet verbs restore implicitly
        $BuildArgs += " /m /restore /t:$Action"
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

$Platform = Fixup-Platform $Platform
$RepoRoot = (Get-Item $Eng).Parent.FullName

if ($Clean) {
    $IsDryRun = [bool]$DryRun
    $ArtifactsRoot = Join-Path $RepoRoot 'artifacts'
    $Doomed = @()
    if (Test-Path $ArtifactsRoot) {
        $Doomed += Get-ChildItem $ArtifactsRoot -Force | Where-Object { $_.Name -ne 'tools' }
    }
    # Skip artifacts, the SDK and git internals; nothing tracked lives in bin/obj
    foreach ($Dir in Get-ChildItem $RepoRoot -Directory -Force | Where-Object { $_.Name -notin 'artifacts', '.dotnet', '.git' }) {
        $Doomed += Get-ChildItem $Dir.FullName -Directory -Recurse -Force -Include bin, obj
    }
    foreach ($Item in $Doomed) {
        # a nested obj may already be gone with its parent
        if (Test-Path -LiteralPath $Item.FullName) {
            if ($IsDryRun) { Write-Host "Would delete $($Item.FullName)" } else { Remove-Item -LiteralPath $Item.FullName -Recurse -Force }
        }
    }
    Write-Host "Clean complete: $($Doomed.Count) item(s) $(if ($IsDryRun) { 'would be ' })deleted."
    exit 0
}

$ProjectSetFiles = $null
$Selected = @(@($Accessibility, $MsBuild, $Gallery, [bool]$Project) | Where-Object { $_ })
if ($Selected.Count -gt 1) {
    Write-Error "-Project, -Accessibility, -MsBuild and -Gallery are mutually exclusive." -ErrorAction Stop
}
if ($Accessibility) { $ProjectSetFiles = @('WPFSamples.Accessibility.sln') }
elseif ($MsBuild) { $ProjectSetFiles = @('WPFSamples.msbuild.sln'); $UseMsBuild = [switch]$true }
elseif ($Gallery) { $ProjectSetFiles = @('Sample Applications\WPFGallery\WPFGallery.sln') }
if ($ProjectSetFiles) {
    $ProjectSetFiles = @($ProjectSetFiles | ForEach-Object { Join-Path $RepoRoot $_ })
}

if ($UseMsBuild) {
    Start-VsDevCmd
}
# Resolve relative to the caller's directory, before the script changes location
$ProjectPath = $null
if ($Project) {
    if (-not (Test-Path -LiteralPath $Project -PathType Leaf)) {
        Write-Error "Project file not found: $Project" -ErrorAction Stop
    }
    $ProjectPath = (Resolve-Path -LiteralPath $Project).ProviderPath
    if ([IO.Path]::GetExtension($ProjectPath) -notin '.sln', '.slnx', '.csproj', '.vbproj', '.fsproj') {
        Write-Error "-Project must be a .sln, .slnx, .csproj, .vbproj or .fsproj file: $Project" -ErrorAction Stop
    }
}
$GlobalJson = Join-Path $RepoRoot 'global.json' 
$NuGetConfig = Join-Path $RepoRoot 'NuGet.config'
$DotNetToolsDirectory = Join-Path $RepoRoot '.dotnet' 
$DotNet = Join-Path $DotNetToolsDirectory 'dotnet.exe'
$Solution = Join-Path $RepoRoot 'WPFSamples.sln'
$MsBuildOnlySolution = Join-Path $RepoRoot 'WPFSamples.msbuild.sln'

$EnsureGlobalJsonSdk = Join-Path $Eng 'EnsureGlobalJsonSdk.ps1'

$OverrideTargetFramework = $null
if ([string]::IsNullOrEmpty($TargetFramework)) {
    if (-not $SdkVersionOverride) {
        $json = (Get-Content $GlobalJson | ConvertFrom-Json)
        $TargetFramework = Get-Tfm $json.sdk.version
    } else {
        $TargetFramework = Get-Tfm $SdkVersionOverride
        $OverrideTargetFramework = $TargetFramework
    }

    if (-not $TargetFramework) {
        Write-Error "TargetFramework could not be identified" -ErrorAction Stop
    }

    Write-Verbose "TargetFramework identified: $TargetFramework"
} else {
    $OverrideTargetFramework = $TargetFramework
}

$ArtifactsBase = Join-Path (Join-Path $RepoRoot 'artifacts') $Configuration
if ($OverrideTargetFramework) {
    $ArtifactsBase = Join-Path $ArtifactsBase $OverrideTargetFramework
}
$Artifacts = Join-Path $ArtifactsBase $Platform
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

    $Action = if ($Publish) { 'publish' } else { 'build' }

    $Targets = if ($ProjectSetFiles) { $ProjectSetFiles } elseif ($Project) { @($ProjectPath) } elseif ($UseMsBuild) { @($Solution, $MsBuildOnlySolution) } else { @($Solution) }

    foreach ($Target in $Targets) {
        $IsSolution = [IO.Path]::GetExtension($Target) -in '.sln', '.slnx'

        $LogFile = Get-LogFile -UseMsBuild $UseMsBuild -SolutionFile $Target -ArtifactsDir $Artifacts -Action $Action
        $LogFiles += $LogFile

        $BuildArgs = Get-BuildArgs -LogFile $LogFile -Platform $Platform -Configuration $Configuration -PublishDir $PublishDir -RuntimeIdentifier $RuntimeIdentifier -TargetFramework $OverrideTargetFramework -Action $Action -ExtraArguments $ExtraArguments -IsSolution:$IsSolution -UseMsBuild:$UseMsBuild
        $Tool = if ($UseMsBuild) { 'msbuild' } else { "$DotNet $Action" }
        $BuildCmd = "$Tool $BuildArgs `"$Target`""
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
