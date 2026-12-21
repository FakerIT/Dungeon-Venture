@echo off
setlocal
chcp 65001 >nul
set "GAME=%~dp0..\..\godot"
set "ENGINE=D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if defined GODOT_BIN set "ENGINE=%GODOT_BIN%"
if not exist "%ENGINE%" (
    for %%G in (godot.exe godot4.exe) do if not "%%~$PATH:G"=="" set "ENGINE=%%~$PATH:G"
)
if not exist "%ENGINE%" (
    echo 请在 GODOT_BIN 中指定 Godot 4.7 的路径。
    pause
    exit /b 1
)
start "" "%ENGINE%" --path "%GAME%" --script "%~dp0lens.gd"
