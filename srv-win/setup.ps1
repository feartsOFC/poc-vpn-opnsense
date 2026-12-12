# SRV-WIN (PoC VPN, versão B) — roda uma vez no primeiro logon, pelo autounattend.
# Cria o usuário vpnteste, a pasta \\SRV-WIN\Arquivos, libera RDP/SMB/ping só para a rede interna e o túnel,
# e apaga o que sobrou de senha do arquivo de respostas.
$ErrorActionPreference = 'Continue'
Start-Transcript -Path C:\setup-srvwin.log
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$redes = @('172.20.77.0/24', '10.99.77.0/24')

# Usuário dos testes
$pw = ConvertTo-SecureString ((Get-Content (Join-Path $dir 'vpnteste.txt') -Raw).Trim()) -AsPlainText -Force
New-LocalUser -Name 'vpnteste' -Password $pw -FullName 'Teste VPN' -PasswordNeverExpires -AccountNeverExpires
Add-LocalGroupMember -Group 'Remote Desktop Users' -Member 'vpnteste'

# Pasta compartilhada + arquivo de teste (512 MB aleatórios, para medir velocidade sem compressão ajudar)
New-Item -ItemType Directory -Path C:\Arquivos -Force | Out-Null
icacls C:\Arquivos /grant 'vpnteste:(OI)(CI)M' | Out-Null
New-SmbShare -Name 'Arquivos' -Path 'C:\Arquivos' -ChangeAccess 'vpnteste' -FullAccess 'Administrators'
$buf = New-Object byte[] (4MB); $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
$fs = [IO.File]::OpenWrite('C:\Arquivos\teste-512MB.bin')
for ($i = 0; $i -lt 128; $i++) { $rng.GetBytes($buf); $fs.Write($buf, 0, $buf.Length) }
$fs.Close()
Set-Content -Path 'C:\Arquivos\LEIA-ME.txt' -Value 'Pasta de teste da PoC da VPN. Pode criar, copiar e apagar arquivos aqui.'

# Rede e firewall do Windows: perfil Privado; RDP, arquivos e ping só da rede interna e do túnel
Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private
Set-ItemProperty -Path 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -Value 0
foreach ($g in 'Remote Desktop', 'File and Printer Sharing') {
    Enable-NetFirewallRule -DisplayGroup $g
    Set-NetFirewallRule -DisplayGroup $g -RemoteAddress $redes
}

# Limpeza: autologon desligado e cópias do arquivo de respostas apagadas
$wl = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
Set-ItemProperty -Path $wl -Name AutoAdminLogon -Value '0'
Remove-ItemProperty -Path $wl -Name DefaultPassword -ErrorAction SilentlyContinue
Remove-Item -Force -ErrorAction SilentlyContinue C:\Windows\Panther\unattend.xml, C:\Windows\Panther\Unattend\unattend.xml, C:\Windows\System32\Sysprep\unattend.xml
Get-SmbShare -Name Arquivos | Format-List Name, Path
Get-NetIPAddress -AddressFamily IPv4 | Format-Table InterfaceAlias, IPAddress, PrefixLength
'SETUP-SRVWIN-OK' | Set-Content C:\setup-srvwin.ok
Stop-Transcript
