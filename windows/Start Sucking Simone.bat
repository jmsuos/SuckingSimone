@echo off
rem Start Sucking Simone (vraagt zelf om beheerdersrechten)
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0SuckingSimone.ps1"
