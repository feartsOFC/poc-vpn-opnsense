@echo off
rem Duplo clique: abre o menu da VPN PoC (pede permissao de administrador)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0cliente-wireguard.ps1"
