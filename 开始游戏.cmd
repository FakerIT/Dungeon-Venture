@echo off
setlocal
set "GAME=%~dp0godot"
set "ENGINE=D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if defined GODOT_BIN set "ENGINE=%GODOT_BIN%"
if not exist "%ENGINE%" (
    for %%G in (godot.exe godot4.exe) do if not "%%~$PATH:G"=="" set "ENGINE=%%~$PATH:G"
)
if not exist "%ENGINE%" (
    echo Godot 4.7 was not found. Set GODOT_BIN to your Godot executable
    echo or open godot\project.godot with Godot 4.7.
    pause
    exit /b 1
)
set "IMPORT="
if not exist "%GAME%\.godot\imported\interiors.png-*.ctex" set "IMPORT=1"
for /l %%L in (2,1,8) do if not exist "%GAME%\.godot\imported\expansion_%%L.png-*.ctex" set "IMPORT=1"
if defined IMPORT (
    echo Importing Dungeon Venture assets...
    start /wait "" "%ENGINE%" --headless --path "%GAME%" --import
    if errorlevel 1 (
        echo Asset import failed.
        pause
        exit /b 1
    )
)
if /i "%~1"=="mutual" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/mutual_preview.gd -- --preview
) else if /i "%~1"=="counter" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/counter_preview.gd -- --preview
) else if /i "%~1"=="priority" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/priority_preview.gd -- --preview
) else if /i "%~1"=="aim" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/aim_preview.gd -- --preview
) else if /i "%~1"=="timeout" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/timeout_preview.gd -- --preview
) else if /i "%~1"=="condition" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/condition_preview.gd -- --preview
) else if /i "%~1"=="wire" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/wire_preview.gd -- --preview
) else if /i "%~1"=="combo" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/combo_preview.gd -- --preview
) else if /i "%~1"=="traps" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/trap_preview.gd -- --preview
) else if /i "%~1"=="maze" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/maze_preview.gd -- --preview
) else if /i "%~1"=="decor" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/decor_preview.gd -- --preview
) else if /i "%~1"=="expansion" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/expansion_preview.gd -- --preview
) else if /i "%~1"=="party" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/party.gd -- --preview
) else if /i "%~1"=="interactions" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/interactions.gd -- --preview
) else if /i "%~1"=="preview" (
    start "" "%ENGINE%" --path "%GAME%" --script res://tests/rooms.gd -- --preview
) else (
    start "" "%ENGINE%" --path "%GAME%"
)
