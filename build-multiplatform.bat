@echo off
setlocal EnableExtensions

set "SCRIPT_DIR=%~dp0"
set "PROJECT=%SCRIPT_DIR%foo_out_wasapi_advanced.vcxproj"
set "COMPONENT_NAME=foo_out_wasapi_advanced"
set "TOOLSET=v143"
set "CONFIG=Release"

if /I "%~1"=="/?" goto :usage
if /I "%~1"=="-h" goto :usage
if /I "%~1"=="--help" goto :usage

set "SDK_DIR=%~1"
set "WTL_DIR=%~2"
set "PLATFORMS=%~3"
if not defined SDK_DIR set "SDK_DIR=%FB2K_SDK%"
if not defined WTL_DIR set "WTL_DIR=%WTL_ROOT%"
if not defined PLATFORMS set "PLATFORMS=Win32 x64 ARM64EC"

if not defined SDK_DIR goto :missing_args
if not defined WTL_DIR goto :missing_args

for %%I in ("%SDK_DIR%") do set "SDK_DIR=%%~fI"
for %%I in ("%WTL_DIR%") do set "WTL_DIR=%%~fI"
if "%SDK_DIR:~-1%"=="\" set "SDK_DIR=%SDK_DIR:~0,-1%"
if "%WTL_DIR:~-1%"=="\" set "WTL_DIR=%WTL_DIR:~0,-1%"

if not exist "%PROJECT%" (
    echo ERROR: Project not found: "%PROJECT%"
    exit /b 1
)
if not exist "%SDK_DIR%\pfc\pfc.vcxproj" (
    echo ERROR: foobar2000 SDK not found in "%SDK_DIR%" - expected pfc\pfc.vcxproj there.
    exit /b 1
)
if not exist "%WTL_DIR%\Include\atlapp.h" (
    echo ERROR: WTL not found in "%WTL_DIR%" - expected Include\atlapp.h there.
    exit /b 1
)

set "PLAT_LIST="
set "BAD_PLATFORM="
for %%P in (%PLATFORMS%) do call :validate_platform %%P
if defined BAD_PLATFORM exit /b 1
if not defined PLAT_LIST goto :missing_args

set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" (
    echo ERROR: Visual Studio vswhere.exe not found: "%VSWHERE%"
    exit /b 1
)

set "VSINSTALL="
for /f "usebackq tokens=*" %%I in (`"%VSWHERE%" -latest -products * -requires Microsoft.Component.MSBuild -property installationPath`) do set "VSINSTALL=%%I"
if not defined VSINSTALL (
    echo ERROR: No Visual Studio installation with MSBuild was found.
    exit /b 1
)

set "MSBUILD=%VSINSTALL%\MSBuild\Current\Bin\MSBuild.exe"
if not exist "%MSBUILD%" (
    echo ERROR: MSBuild not found: "%MSBUILD%"
    exit /b 1
)

set "ATL_ROOT="
set "ATL_FALLBACK="
for /d %%I in ("%VSINSTALL%\VC\Tools\MSVC\14.4*") do if not defined ATL_ROOT if exist "%%I\atlmfc\include\atlbase.h" set "ATL_ROOT=%%I"
if not defined ATL_ROOT for /d %%I in ("%VSINSTALL%\VC\Tools\MSVC\14.3*") do if exist "%%I\atlmfc\include\atlbase.h" set "ATL_ROOT=%%I"
if not defined ATL_ROOT (
    for /d %%I in ("%VSINSTALL%\VC\Tools\MSVC\*") do if exist "%%I\atlmfc\include\atlbase.h" (
        set "ATL_ROOT=%%I"
        set "ATL_FALLBACK=1"
    )
)
if not defined ATL_ROOT goto :no_atl
set "ATL_INCLUDE=%ATL_ROOT%\atlmfc\include"
if defined ATL_FALLBACK echo WARNING: No ATL for the v143 toolset is installed. Using newer ATL headers from "%ATL_INCLUDE%"
echo Using ATL headers: "%ATL_INCLUDE%"

for %%P in (%PLAT_LIST%) do call :check_target %%P

echo Platforms to build:%PLAT_LIST%
call "%SCRIPT_DIR%clean.bat"
if errorlevel 1 goto :failed

for %%P in (%PLAT_LIST%) do (
    call :build_platform %%P
    if errorlevel 1 goto :failed
)

set "DLL_X86=%SCRIPT_DIR%Win32\%CONFIG%\%COMPONENT_NAME%.dll"
set "DLL_X64=%SCRIPT_DIR%x64\%CONFIG%\%COMPONENT_NAME%.dll"
set "DLL_ARM=%SCRIPT_DIR%ARM64EC\%CONFIG%\%COMPONENT_NAME%.dll"
set "PACKAGE=%SCRIPT_DIR%%COMPONENT_NAME%.fb2k-component"

set "PKG_ARGS=-Out "%PACKAGE%""
if exist "%DLL_X86%" set "PKG_ARGS=%PKG_ARGS% -X86 "%DLL_X86%""
if exist "%DLL_X64%" set "PKG_ARGS=%PKG_ARGS% -X64 "%DLL_X64%""
if exist "%DLL_ARM%" set "PKG_ARGS=%PKG_ARGS% -Arm64Ec "%DLL_ARM%""

echo Packaging...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%package.ps1" %PKG_ARGS%
if errorlevel 1 goto :failed

echo.
echo Created installable component: "%PACKAGE%"
exit /b 0

:validate_platform
set "CANON="
if /I "%~1"=="Win32" set "CANON=Win32"
if /I "%~1"=="x86" set "CANON=Win32"
if /I "%~1"=="x64" set "CANON=x64"
if /I "%~1"=="ARM64EC" set "CANON=ARM64EC"
if not defined CANON goto :bad_platform
set "PLAT_LIST=%PLAT_LIST% %CANON%"
exit /b 0

:bad_platform
echo ERROR: Unknown platform "%~1". Use Win32, x64 and/or ARM64EC.
set "BAD_PLATFORM=1"
exit /b 1

:check_target
set "TARGET_ARCH=x64"
set "TARGET_PACKAGE=MSVC v143 - VS 2022 C++ x64/x86 build tools"
if /I "%~1"=="Win32" set "TARGET_ARCH=x86"
if /I "%~1"=="ARM64EC" set "TARGET_ARCH=arm64"
if /I "%~1"=="ARM64EC" set "TARGET_PACKAGE=MSVC v143 - VS 2022 C++ ARM64/ARM64EC build tools"
set "TARGET_FOUND="
for /d %%I in ("%VSINSTALL%\VC\Tools\MSVC\14.4*") do if exist "%%I\bin\Hostx64\%TARGET_ARCH%\cl.exe" set "TARGET_FOUND=1"
for /d %%I in ("%VSINSTALL%\VC\Tools\MSVC\14.3*") do if exist "%%I\bin\Hostx64\%TARGET_ARCH%\cl.exe" set "TARGET_FOUND=1"
if not defined TARGET_FOUND echo WARNING: No v143 compiler for %~1 found. If the build fails with MSB8020, install "%TARGET_PACKAGE%" in the Visual Studio Installer.
exit /b 0

:build_platform
set "PLAT=%~1"
echo.
echo ===========================================================================
echo  %COMPONENT_NAME% - %PLAT% - %CONFIG%
echo ===========================================================================

set "ATL_ARCH=%PLAT%"
if /I "%PLAT%"=="Win32" set "ATL_ARCH=x86"
if /I "%PLAT%"=="ARM64EC" set "ATL_ARCH=arm64"
set "ATL_LIBRARY_DIR="
if exist "%ATL_ROOT%\atlmfc\lib\%ATL_ARCH%\atls.lib" set "ATL_LIBRARY_DIR=%ATL_ROOT%\atlmfc\lib\%ATL_ARCH%"
if not defined ATL_LIBRARY_DIR if exist "%ATL_ROOT%\atlmfc\lib\spectre\%ATL_ARCH%\atls.lib" set "ATL_LIBRARY_DIR=%ATL_ROOT%\atlmfc\lib\spectre\%ATL_ARCH%"
if not defined ATL_LIBRARY_DIR goto :no_atl_library
echo Using ATL libraries: "%ATL_LIBRARY_DIR%"

call :build_sdk "%SDK_DIR%\pfc\pfc.vcxproj"
if errorlevel 1 exit /b 1
call :build_sdk "%SDK_DIR%\foobar2000\SDK\foobar2000_SDK.vcxproj"
if errorlevel 1 exit /b 1
call :build_sdk "%SDK_DIR%\foobar2000\foobar2000_component_client\foobar2000_component_client.vcxproj"
if errorlevel 1 exit /b 1

set "PREVIOUS_CL=%CL%"
set "CL=%CL% /I"%WTL_DIR%\Include" /I"%ATL_INCLUDE%""
call :build_sdk "%SDK_DIR%\foobar2000\helpers\foobar2000_sdk_helpers.vcxproj"
set "BUILD_RESULT=%ERRORLEVEL%"
set "CL=%PREVIOUS_CL%"
if not "%BUILD_RESULT%"=="0" exit /b 1

echo Building component for %PLAT%...
call "%MSBUILD%" "%PROJECT%" /t:Build /p:Configuration=%CONFIG% /p:Platform=%PLAT% /p:PlatformToolset=%TOOLSET% "/p:Fb2kSdkRoot=%SDK_DIR%" "/p:WtlRoot=%WTL_DIR%" "/p:AtlInclude=%ATL_INCLUDE%" "/p:AtlLibraryDir=%ATL_LIBRARY_DIR%" /m:1 /nologo
if errorlevel 1 exit /b 1

if not exist "%SCRIPT_DIR%%PLAT%\%CONFIG%\%COMPONENT_NAME%.dll" (
    echo ERROR: Expected DLL was not produced for %PLAT%.
    exit /b 1
)
exit /b 0

:build_sdk
echo Building SDK library: %~nx1 [%PLAT%]
call "%MSBUILD%" "%~1" /t:Build /p:Configuration=%CONFIG% /p:Platform=%PLAT% /p:PlatformToolset=%TOOLSET% "/p:OutDir=%~dp1%PLAT%\%CONFIG%\\" /m:1 /nologo
exit /b %ERRORLEVEL%

:no_atl
echo ERROR: No ATL headers ^(atlmfc\include\atlbase.h^) found under "%VSINSTALL%".
echo Install the "C++ ATL for latest v143 build tools" component in the Visual Studio Installer.
exit /b 1

:no_atl_library
echo ERROR: ATL atls.lib not found for %PLAT% under "%ATL_ROOT%\atlmfc\lib".
echo Install the ATL library for this target architecture, or select an ATL toolset containing it.
exit /b 1

:missing_args
echo ERROR: SDK path, WTL path and/or platform list not given.
echo.
:usage
echo Usage: build-multiplatform.bat [FOOBAR2000_SDK_ROOT] [WTL_ROOT] ["PLATFORMS"]
echo.
echo   FOOBAR2000_SDK_ROOT  folder that contains pfc\ and foobar2000\  - or set FB2K_SDK
echo   WTL_ROOT             folder that contains Include\atlapp.h        - or set WTL_ROOT
echo   PLATFORMS            any of Win32, x64, ARM64EC (default: all three)
echo.
echo Example: build-multiplatform.bat C:\dev\foobar-SDK-2026-10-01 C:\dev\WTL10_01_Release
exit /b 1

:failed
echo.
echo Build or packaging failed.
echo If MSBuild reported MSB8020 a v143 build tools component for that platform is not installed in Visual Studio.
exit /b 1