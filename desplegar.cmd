@echo off
rem Doble clic para desplegar. Admite los mismos parametros que desplegar.ps1.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0desplegar.ps1" %*
echo.
pause
