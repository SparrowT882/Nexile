@echo off
title Nexile kaldirma
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0kur.ps1" -Kaldir
pause
