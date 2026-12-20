@echo off
rem Psi-Ops launcher: checks the two DLSS 5 settings, then starts PsiOps.exe.
start "" /b powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0Start-PsiOps.ps1"
