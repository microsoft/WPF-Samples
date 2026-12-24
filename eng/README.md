# Build Script

```none
NAME
    build.ps1

SYNOPSIS
    Builds and publishes the projects


SYNTAX
    build.ps1 [-Platform <String>] [-Configuration <String>] [-TargetFramework <String>] [-Project <String>] [-Publish] [-Clean] [-DryRun] [-UseMsBuild] [<CommonParameters>]


DESCRIPTION
    Builds and publishes the projects under artifacts\. Provides control over what TargetFramework to build against,
    which build engine to use (dotnet vs. MSBuild), and what architecture (x86, x64) to build.


PARAMETERS
    -Platform <String>
        The Platform architecture to build.
        Valid values are AnyCPU, 'Any CPU', x86, Win32, x64, amd64, and ARM64.

        The default is $env:PROCESSOR_ARCHITECTURE, i.e., the architecture of the current
        OS.

        amd64 is equivalent to x64
        Win32 is equivalent to x86
        'Any CPU' is equivalent to AnyCPU
        For AnyCPU, the script sets the RuntimeIdentifier of a project build or a publish from $env:PROCESSOR_ARCHITECTURE.

    -Configuration <String>
        The build configuration

        Valid values are Debug, Release
        The default is Debug

    -TargetFramework <String>
        The TargetFramework to build for.

        By default each project builds for its own <TargetFramework> and artifacts go to artifacts\<Configuration>\<Platform>.
        When supplied, the framework is forced and artifacts go to artifacts\<Configuration>\<TargetFramework>\<Platform>.

        Alternative TargetFramework can be supplied to build. Currently, net8.0-windows, net9.0-windows, net10.0-windows and net11.0-windows are supported.

    -Project <String>
        Path (relative or absolute) to a single .sln, .slnx, .csproj, .vbproj or .fsproj file to build instead of WPFSamples.sln.

    -Accessibility [<SwitchParameter>]
                Build WPFSamples.Accessibility.sln.

    -MsBuild [<SwitchParameter>]
                Build WPFSamples.msbuild.sln (implies -UseMsBuild).

    -Gallery [<SwitchParameter>]
                Build Sample Applications\WPFGallery\WPFGallery.sln.

                -Project, -Accessibility, -MsBuild and -Gallery are mutually exclusive.

    -Publish [<SwitchParameter>]
        Publish the output to artifacts\...\publish. By default only a build is done.

    -Clean [<SwitchParameter>]
        Delete the build outputs and exit without building. Removes everything under artifacts\ except
        artifacts\tools, and every bin and obj folder in the repo. The .dotnet SDK folder is left alone.

    -DryRun [<SwitchParameter>]
        When this switch is specified, the build is simulated, but the actual build is not run.

    -UseMsBuild [<SwitchParameter>]
        When this switch is specified, MSBuild is used as the build engine instead of dotnet.exe.
        This requires that VS2022 be installed and avaialble on the local machine.

        Some projects in this repo can be built only using MSBuild.

    <CommonParameters>
        This cmdlet supports the common parameters: Verbose, Debug,
        ErrorAction, ErrorVariable, WarningAction, WarningVariable,
        OutBuffer, PipelineVariable, and OutVariable. For more information, see
        about_CommonParameters (https:/go.microsoft.com/fwlink/?LinkID=113216).

    -------------------------- EXAMPLE 1 --------------------------
    PS C:\>build.ps1

    Builds the repo
    -------------------------- EXAMPLE 2 --------------------------
    PS C:\>build.ps1 -TargetFramework net10.0-windows -UseMsBuild

    Builds the repo using MSBuild for net10.0-windows TFM
    -------------------------- EXAMPLE 3 --------------------------
    PS C:\>build.ps1 -UseMsBuild -Platform x86 -Configuration Release

    Builds the repo using MSBuild for x86 platform & Release configuration

ROOT WRAPPER
    build.cmd in the repo root calls eng\build.ps1. Arguments are passed as is; any that the script does not
    recognize, such as /p:Name=Value, are forwarded to the dotnet or MSBuild command.

    PS C:\>.\build.cmd -Configuration Release -Publish /p:Version=1.2.3

```
