@echo off
setlocal EnableDelayedExpansion
net session >nul 2>&1
if %errorlevel% neq 0 (powershell -Command "Start-Process '%~f0' -Verb RunAs" & exit /b)
where wsl.exe >nul 2>&1 || (wsl --install -d Ubuntu-24.04 & pause & exit /b)
wsl -l -q | findstr /i "Ubuntu" >nul 2>&1 || (wsl --install -d Ubuntu-24.04 & pause & exit /b)
wsl -u root bash -c "grep -q 'systemd=true' /etc/wsl.conf 2>/dev/null || printf '[boot]\nsystemd=true\n' >> /etc/wsl.conf"
wsl -u root bash -c "command -v podman >/dev/null && command -v distrobox >/dev/null || (apt-get update && apt-get install -y podman distrobox)"
for /f "delims=" %%i in ('wsl wslpath -a "%~dp0"') do set "WSL_DIR=%%i"
wsl bash -c "cd '%WSL_DIR%' && sed -i 's/\r$//' setup_eda_box.sh distrobox.ini Containerfile && chmod +x setup_eda_box.sh && ./setup_eda_box.sh"
pause
