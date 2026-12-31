@echo off
rem ============================================================================
rem ai-cli.cmd <name> <npm-package> <node-dir> <log-file> <result-file>
rem
rem Optional AI CLI install (owner 12/31, "AI CLI together"). Started by the installer through
rem ExecAsOriginalUser, so it runs as the ORIGINAL (non-elevated) user: the npm global prefix and
rem PATH are that user's. A batch file, so the PowerShell execution policy does not apply.
rem
rem   1. If <name> already resolves on PATH (or in %APPDATA%\npm, %USERPROFILE%\.local\bin):
rem      skip, report the version.                                             exit 10
rem   2. Otherwise: <node-dir>\npm.cmd install -g --prefix "%APPDATA%\npm" <npm-package>
rem      installed and "<name> --version" runs                                 exit 0
rem      npm failed                                                             exit 1
rem      npm succeeded but %APPDATA%\npm\<name>.cmd is missing                 exit 2
rem   bad arguments                                                             exit 3
rem
rem <result-file> gets one line: state;version;path   (state = present|installed|failed|broken)
rem <log-file> gets the full npm output (appended).
rem ============================================================================
setlocal EnableExtensions DisableDelayedExpansion
set "N=%~1"
set "PKG=%~2"
set "NODEDIR=%~3"
set "LOG=%~4"
set "RES=%~5"
if "%N%"=="" exit /b 3
if "%PKG%"=="" exit /b 3
if "%NODEDIR%"=="" exit /b 3
if "%RES%"=="" exit /b 3
if "%LOG%"=="" set "LOG=%LOCALAPPDATA%\IST-CLI\ai-install.log"
for %%d in ("%LOG%") do if not exist "%%~dpd" mkdir "%%~dpd" >nul 2>&1

set "PREFIX=%APPDATA%\npm"
rem The user's own PATH first (an existing install wins), then the standard user locations,
rem then the bundled node (so npm shims that call "node" can run when no other node exists).
set "PATH=%PATH%;%PREFIX%;%USERPROFILE%\.local\bin;%NODEDIR%"

>>"%LOG%" echo ==== %DATE% %TIME% %N% (%PKG%) user=%USERNAME% prefix=%PREFIX%
set "WHERE="
set "VER="
for /f "delims=" %%p in ('where %N% 2^>nul') do call :pick "%%p"
if not defined WHERE goto install
call :version
>>"%LOG%" echo already installed: %WHERE% version=%VER% - skipped
>"%RES%" echo present;%VER%;%WHERE%
exit /b 10

:install
>>"%LOG%" echo installing: "%NODEDIR%\npm.cmd" install -g --prefix "%PREFIX%" %PKG%
set "PATH=%NODEDIR%;%PATH%"
call "%NODEDIR%\npm.cmd" install -g --prefix "%PREFIX%" --no-fund --no-audit --fetch-retries=1 --fetch-timeout=60000 %PKG% >>"%LOG%" 2>&1
set "RC=%ERRORLEVEL%"
>>"%LOG%" echo npm exit code %RC%
if not "%RC%"=="0" goto failed
if not exist "%PREFIX%\%N%.cmd" goto broken
set "WHERE=%PREFIX%\%N%.cmd"
call :version
>>"%LOG%" echo installed: %WHERE% version=%VER%
>"%RES%" echo installed;%VER%;%WHERE%
exit /b 0

:failed
>"%RES%" echo failed;npm exit %RC%;
exit /b 1

:broken
>>"%LOG%" echo npm succeeded but %PREFIX%\%N%.cmd is missing
>"%RES%" echo broken;;%PREFIX%\%N%.cmd
exit /b 2

rem first hit with a runnable extension ("where" also lists the extensionless sh shim npm writes)
:pick
if defined WHERE goto :eof
if /i "%~x1"==".exe" set "WHERE=%~1"
if /i "%~x1"==".cmd" set "WHERE=%~1"
if /i "%~x1"==".bat" set "WHERE=%~1"
goto :eof

:version
set "VER="
for /f "delims=" %%v in ('call "%WHERE%" --version 2^>nul') do if not defined VER set "VER=%%v"
if not defined VER set "VER=unknown"
goto :eof
