@echo off
REM play.bat - Windows launcher for Pokemon: Synthesis
REM Automatically installs Git and Ruby if missing

setlocal enabledelayedexpansion

set "PROJECT_DIR=%~dp0"
set "GAME_DIR=%PROJECT_DIR%game_data"
set "DATA_DIR=%GAME_DIR%\Data"
set "CHANGES_DIR=%PROJECT_DIR%dialogue_changes"
REM The mod is written against this exact upstream commit; keep in sync with
REM build_and_launch.sh and .github/workflows/validate.yml.
set "GAME_REPO=https://github.com/infinitefusion/infinitefusion-e18"
set "GAME_COMMIT=064a09664aca2e83e28dff436fa37fff72236481"

echo ===============================================
echo   Pokemon: Synthesis - Windows Launcher
echo ===============================================
echo.

REM -- Check prerequisites, auto-install if missing --
set "MISSING=0"
where git >nul 2>&1 || set "MISSING=1"
where ruby >nul 2>&1 || set "MISSING=1"

if "!MISSING!"=="1" (
    echo [INFO] Missing dependencies detected. Running setup...
    echo.
    call "%PROJECT_DIR%setup_windows.bat"
    if errorlevel 1 (
        echo [ERROR] Setup failed. See messages above.
        pause
        exit /b 1
    )
    REM Refresh PATH from registry so we can find newly installed programs
    for /f "tokens=2*" %%a in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment" /v Path 2^>nul') do set "SYS_PATH=%%b"
    for /f "tokens=2*" %%a in ('reg query "HKCU\Environment" /v Path 2^>nul') do set "USR_PATH=%%b"
    if defined SYS_PATH if defined USR_PATH set "PATH=!SYS_PATH!;!USR_PATH!"
    REM Re-check after setup
    where git >nul 2>&1 || (
        echo.
        echo [INFO] Please close this window and double-click play.bat again.
        echo        Git/Ruby were just installed and need a fresh terminal to work.
        pause
        exit /b 0
    )
    where ruby >nul 2>&1 || (
        echo.
        echo [INFO] Please close this window and double-click play.bat again.
        echo        Git/Ruby were just installed and need a fresh terminal to work.
        pause
        exit /b 0
    )
)

REM -- Clone game data if needed --
if exist "%DATA_DIR%" (
    echo [OK] Game data already present.
) else (
    echo [INFO] Cloning Pokemon Infinite Fusion game data at the pinned commit...
    echo        This is a large download and may take a while.
    if not exist "%GAME_DIR%" mkdir "%GAME_DIR%"
    git -C "%GAME_DIR%" init -q
    git -C "%GAME_DIR%" remote add origin "%GAME_REPO%"
    git -C "%GAME_DIR%" fetch --depth 1 origin %GAME_COMMIT%
    if errorlevel 1 (
        echo [ERROR] Failed to fetch game data commit %GAME_COMMIT%.
        pause
        exit /b 1
    )
    git -C "%GAME_DIR%" checkout -q FETCH_HEAD
    if errorlevel 1 (
        echo [ERROR] Failed to check out game data commit %GAME_COMMIT%.
        pause
        exit /b 1
    )
    echo [OK] Game data cloned.
)

REM -- Remove encrypted archive so game reads loose files --
REM RPG Maker XP packages data into Game.rgssad. If this file exists,
REM Game.exe reads from it instead of the Data/ folder, which means
REM our injected .rxdata files get ignored. Renaming it forces the
REM game to fall back to the loose files.
if exist "%GAME_DIR%\Game.rgssad" (
    echo [INFO] Found Game.rgssad - renaming so game reads loose Data files...
    rename "%GAME_DIR%\Game.rgssad" "Game.rgssad.bak"
    echo [OK] Renamed to Game.rgssad.bak
)
if exist "%GAME_DIR%\Game.rgss2a" (
    echo [INFO] Found Game.rgss2a - renaming...
    rename "%GAME_DIR%\Game.rgss2a" "Game.rgss2a.bak"
)
if exist "%GAME_DIR%\Game.rgss3a" (
    echo [INFO] Found Game.rgss3a - renaming...
    rename "%GAME_DIR%\Game.rgss3a" "Game.rgss3a.bak"
)

REM -- Back up originals (every map, CommonEvents, the three trainer files) --
REM A file is only backed up if it is unmodified: injected data is never an original.
if not exist "%GAME_DIR%\.originals" mkdir "%GAME_DIR%\.originals"
set "REFUSED=0"
for %%f in ("%DATA_DIR%\Map*.rxdata" "%DATA_DIR%\CommonEvents.rxdata" "%DATA_DIR%\trainers.dat" "%DATA_DIR%\trainers_expert.dat" "%DATA_DIR%\trainers_remix.dat") do (
    if exist "%%~f" if not exist "%GAME_DIR%\.originals\%%~nxf" call :backup_one "%%~nxf"
)
if not "!REFUSED!"=="0" (
    echo [ERROR] !REFUSED! file^(s^) in %DATA_DIR% are already modified and have no original backup.
    echo         Restore them first:  git -C "%GAME_DIR%" checkout -- Data
    pause
    exit /b 1
)

REM -- Restore originals before injection --
echo [INFO] Restoring original files before injection...
for %%f in ("%GAME_DIR%\.originals\*.rxdata") do copy /y "%%f" "%DATA_DIR%\%%~nxf" >nul
for %%f in ("%GAME_DIR%\.originals\trainers*.dat") do copy /y "%%f" "%DATA_DIR%\%%~nxf" >nul
REM Marker: Data now holds (or is about to hold) injected files.
type nul > "%DATA_DIR%\.synthesis_injected"

REM -- Add Synthesis trainer entries --
if exist "%PROJECT_DIR%tools\add_trainer.rb" (
    echo [INFO] Adding Synthesis trainer entries...
    ruby "%PROJECT_DIR%tools\add_trainer.rb" "%GAME_DIR%"
)

REM -- Inject dialogue --
echo [INFO] Injecting Synthesis dialogue...
set "INJECT_COUNT=0"
for %%f in ("%CHANGES_DIR%\*.json") do (
    echo [INFO] Injecting: %%~nxf
    ruby "%PROJECT_DIR%tools\inject_dialogue.rb" "%DATA_DIR%" "%%f"
    if errorlevel 1 (
        echo [ERROR] Injection failed for %%~nxf
        echo.
        echo If you see Ruby errors above, try running this manually:
        echo   ruby "%PROJECT_DIR%tools\inject_dialogue.rb" "%DATA_DIR%" "%%f"
        pause
        exit /b 1
    )
    set /a INJECT_COUNT+=1
)

if !INJECT_COUNT!==0 (
    echo [WARN] No dialogue files found in %CHANGES_DIR%
    echo        Something may be wrong with your checkout.
    pause
    exit /b 1
)
echo [OK] Dialogue injection complete - processed !INJECT_COUNT! files.

REM -- Launch --
if exist "%GAME_DIR%\Game.exe" (
    echo.
    echo [INFO] Launching Pokemon: Synthesis...
    echo        If the game shows vanilla dialogue, please report it.
    echo.
    pause
    cd /d "%GAME_DIR%"
    start "" "Game.exe"
) else (
    echo [ERROR] Game.exe not found in %GAME_DIR%.
    pause
    exit /b 1
)

exit /b 0

:backup_one
REM %1 = file name in Data. Copies it to .originals only if it is unmodified.
set "PRISTINE=1"
if exist "%GAME_DIR%\.git" (
    git -C "%GAME_DIR%" diff --quiet HEAD -- "Data/%~1"
    if errorlevel 1 set "PRISTINE=0"
) else (
    if exist "%DATA_DIR%\.synthesis_injected" set "PRISTINE=0"
)
if "%PRISTINE%"=="1" (
    copy "%DATA_DIR%\%~1" "%GAME_DIR%\.originals\%~1" >nul
) else (
    echo [WARN] Not backing up %~1: it is already modified.
    set /a REFUSED+=1
)
goto :eof
