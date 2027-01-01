@echo off
setlocal
set "ISO=%~dp0dist\RustLinux-E625-amd64.iso"
where qemu-system-x86_64.exe >nul 2>nul
if errorlevel 1 (
  echo QEMU was not found. Install a Windows build of QEMU first.
  pause
  exit /b 1
)
if not exist "%ISO%" (
  echo ISO not found: %ISO%
  pause
  exit /b 1
)
qemu-system-x86_64.exe -machine q35 -m 2048 -smp 2 -boot d -cdrom "%ISO%" -nic user,model=e1000 -vga std
endlocal
