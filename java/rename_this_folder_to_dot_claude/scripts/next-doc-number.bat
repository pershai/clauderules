@echo off
REM Prints the next free document number (6 digits) in a docs folder.
REM Usage:   next-doc-number.bat <folder-path>
REM Example: next-doc-number.bat docs\01_change_plans
REM A folder that does not exist yet starts at 000001. Numbered files and
REM numbered folders (docs\05_bug_reports\000001-x\) both count.
REM Same behaviour as next-doc-number.sh. The short form of older versions,
REM next-doc-number.bat 01_change_plans, still means docs\01_change_plans.

setlocal enabledelayedexpansion

if "%~1"=="" (
    >&2 echo Usage: %~nx0 ^<folder-path^>
    >&2 echo Example: %~nx0 docs\01_change_plans
    exit /b 1
)

set "DIR=%~1"
if not exist "%DIR%\" if exist "docs\%DIR%\" set "DIR=docs\%DIR%"

if not exist "%DIR%\" (
    echo 000001
    exit /b 0
)

REM Six-digit prefixes compare correctly as strings
set "HIGHEST=000000"
for /f "delims=" %%f in ('dir /b "%DIR%" 2^>nul ^| findstr /r "^[0-9][0-9][0-9][0-9][0-9][0-9]-"') do (
    set "NAME=%%f"
    set "NUM=!NAME:~0,6!"
    if "!NUM!" gtr "!HIGHEST!" set "HIGHEST=!NUM!"
)

REM 1%HIGHEST% - 1000000: the number without its leading zeros (not octal)
set /a NEXT=1%HIGHEST% - 1000000 + 1
set "PADDED=00000%NEXT%"
echo %PADDED:~-6%
exit /b 0
