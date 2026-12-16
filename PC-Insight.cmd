@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -File "%~dp0prototype\desktop-01\Start-PCInsight.ps1"
exit /b %errorlevel%
