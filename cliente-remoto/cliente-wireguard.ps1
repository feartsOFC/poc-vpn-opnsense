<#
  PoC VPN - cliente WireGuard do usuário remoto (Windows 10/11)

  Etapas (dá para rodar sem parâmetro e escolher no menu):
    Preparar  instala o WireGuard, gera as chaves NESTA máquina e cria um relatório para mandar ao administrador da VPN
              (o relatório não tem segredo: só a chave PÚBLICA e a rede desta máquina)
    Conectar  grava o túnel com os 2 dados que o administrador da VPN mandar (Endpoint e chave do servidor) e liga o túnel
    Testar    confere túnel, arquivos (445) e área de trabalho remota (3389) do SRV-WIN
    Remover   desliga e apaga o túnel e a chave; com -DesinstalarWireGuard remove o programa também

  Exemplos:
    powershell -ExecutionPolicy Bypass -File .\cliente-wireguard.ps1 -Etapa Preparar
    powershell -ExecutionPolicy Bypass -File .\cliente-wireguard.ps1 -Etapa Conectar -Endpoint 177.1.2.3:51820 -ChaveServidor "abc...="
#>
[CmdletBinding()]
param(
    [ValidateSet('Preparar', 'Conectar', 'Testar', 'Remover')][string]$Etapa,
    [string]$Endpoint,
    [string]$ChaveServidor,
    [switch]$DesinstalarWireGuard
)

$ErrorActionPreference = 'Stop'

# ---- dados fixos da PoC (iguais ao plano) ----
$Tunel        = 'wg-poc'
$EnderecoVpn  = '10.99.77.2/32'
$RedesPoC     = @('10.99.77.0/24', '172.20.77.0/24')
$Servidor     = '172.20.77.10'
$UsuarioRdp   = 'SRV-WIN\vpnteste'
$Pasta        = Join-Path $env:ProgramData 'VPN-PoC'
$WgDir        = Join-Path $env:ProgramFiles 'WireGuard'
$WgExe        = Join-Path $WgDir 'wireguard.exe'
$Wg           = Join-Path $WgDir 'wg.exe'
$ChavePriv    = Join-Path $Pasta 'privada.key'
$Conf         = Join-Path $Pasta "$Tunel.conf"
$Servico      = "WireGuardTunnel`$$Tunel"
$Desktop      = [Environment]::GetFolderPath('Desktop')
$Relatorio    = Join-Path $Desktop 'VPN-PoC-relatorio.txt'

function Ok($m)    { Write-Host "[OK] $m" -ForegroundColor Green }
function Aviso($m) { Write-Host "[!!] $m" -ForegroundColor Yellow }
function Falha($m) { Write-Host "[XX] $m" -ForegroundColor Red }
function Passo($m) { Write-Host "`n== $m" -ForegroundColor Cyan }

# ---- roda como administrador (abre outra janela pedindo permissão, se precisar) ----
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-NoExit', '-File', "`"$PSCommandPath`"")
    if ($Etapa)                { $a += @('-Etapa', $Etapa) }
    if ($Endpoint)             { $a += @('-Endpoint', $Endpoint) }
    if ($ChaveServidor)        { $a += @('-ChaveServidor', "`"$ChaveServidor`"") }
    if ($DesinstalarWireGuard) { $a += '-DesinstalarWireGuard' }
    Start-Process powershell.exe -Verb RunAs -ArgumentList $a
    return
}

# ---- rede ----
function IpParaNumero([string]$ip) {
    $b = [Net.IPAddress]::Parse($ip).GetAddressBytes()
    [Array]::Reverse($b)
    [BitConverter]::ToUInt32($b, 0)
}
function RedesSeSobrepoem([string]$a, [string]$b) {
    $ia, $pa = $a.Split('/'); $ib, $pb = $b.Split('/')
    $p = [Math]::Min([int]$pa, [int]$pb)
    $max = [uint64][uint32]::MaxValue
    $mascara = if ($p -eq 0) { [uint64]0 } else { ($max -shl (32 - $p)) -band $max }
    (([uint64](IpParaNumero $ia)) -band $mascara) -eq (([uint64](IpParaNumero $ib)) -band $mascara)
}
function RedesDaMaquina {
    Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and $_.InterfaceAlias -ne $Tunel } |
        ForEach-Object {
            $gw = (Get-NetIPConfiguration -InterfaceIndex $_.InterfaceIndex -ErrorAction SilentlyContinue).IPv4DefaultGateway.NextHop
            [pscustomobject]@{
                Adaptador = $_.InterfaceAlias
                Rede      = "$($_.IPAddress)/$($_.PrefixLength)"
                Gateway   = if ($gw) { $gw } else { '-' }
            }
        }
}
function ConferirConflitos {
    $conflitos = @()
    foreach ($r in RedesDaMaquina) {
        foreach ($poc in $RedesPoC) {
            if (RedesSeSobrepoem $r.Rede $poc) { $conflitos += "$($r.Adaptador) $($r.Rede) colide com $poc" }
        }
    }
    $conflitos
}

# ---- instalação ----
function InstalarWireGuard {
    if (Test-Path $WgExe) { Ok 'WireGuard já instalado'; return }
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Passo 'Instalando o WireGuard pelo winget'
        & winget install --id WireGuard.WireGuard -e --silent --accept-package-agreements --accept-source-agreements
        if (Test-Path $WgExe) { Ok 'WireGuard instalado (winget)'; return }
        Aviso 'O winget não instalou; tentando pelo site oficial'
    }
    Passo 'Baixando o WireGuard do site oficial (download.wireguard.com)'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $arq = switch ($env:PROCESSOR_ARCHITECTURE) { 'ARM64' { 'arm64' } 'x86' { 'x86' } default { 'amd64' } }
    $base = 'https://download.wireguard.com/windows-client/'
    $pagina = (Invoke-WebRequest -UseBasicParsing $base).Content
    $msi = [regex]::Matches($pagina, "wireguard-$arq-[0-9.]+\.msi") | ForEach-Object { $_.Value } | Select-Object -Unique |
        Sort-Object { [version]($_ -replace "^wireguard-$arq-", '' -replace '\.msi$', '') } | Select-Object -Last 1
    if (-not $msi) { throw 'Não achei o instalador no site oficial.' }
    $destino = Join-Path $env:TEMP $msi
    Invoke-WebRequest -UseBasicParsing ($base + $msi) -OutFile $destino
    $assinatura = Get-AuthenticodeSignature $destino
    if ($assinatura.Status -ne 'Valid' -or $assinatura.SignerCertificate.Subject -notmatch 'WireGuard') {
        Remove-Item $destino -Force
        throw "Assinatura do instalador inválida ($($assinatura.Status)). Nada foi instalado."
    }
    $p = Start-Process msiexec.exe -ArgumentList "/i `"$destino`" /qn DO_NOT_LAUNCH=1" -Wait -PassThru
    Remove-Item $destino -Force -ErrorAction SilentlyContinue
    if ($p.ExitCode -ne 0 -or -not (Test-Path $WgExe)) { throw "A instalação falhou (código $($p.ExitCode))." }
    Ok "WireGuard instalado ($msi, assinatura válida)"
}

function CriarPastaProtegida {
    New-Item -ItemType Directory -Force $Pasta | Out-Null
    # só Administradores e SYSTEM leem a pasta (a chave privada fica aqui)
    & icacls $Pasta /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' | Out-Null
}

function ServicoDoTunel { Get-Service -Name $Servico -ErrorAction SilentlyContinue }

# ---- etapas ----
function Preparar {
    Passo 'Sistema'
    $os = Get-CimInstance Win32_OperatingSystem
    $sistema = "$($os.Caption) (versão $($os.Version), build $($os.BuildNumber), $env:PROCESSOR_ARCHITECTURE)"
    Write-Host $sistema

    Passo 'Redes desta máquina'
    $redes = @(RedesDaMaquina)
    $redes | Format-Table -AutoSize | Out-String | Write-Host
    $conflitos = @(ConferirConflitos)
    if ($conflitos.Count) { $conflitos | ForEach-Object { Falha $_ } } else { Ok 'Nenhuma colisão com 10.99.77.0/24 nem 172.20.77.0/24' }

    InstalarWireGuard

    Passo 'Chaves (geradas aqui, a privada nunca sai desta máquina)'
    CriarPastaProtegida
    if (Test-Path $ChavePriv) {
        Aviso 'Já existe uma chave desta PoC; mantendo a mesma (rode a etapa Remover para gerar outra)'
    } else {
        (& $Wg genkey).Trim() | Set-Content -Encoding ascii -NoNewline $ChavePriv
        Ok 'Chave privada criada'
    }
    $publica = ((Get-Content $ChavePriv -Raw).Trim() | & $Wg pubkey).Trim()

    $texto = @(
        'VPN PoC - relatório da máquina do cliente remoto'
        "Data: $(Get-Date -Format 'dd/MM/yyyy HH:mm')"
        "Computador: $env:COMPUTERNAME"
        "Sistema: $sistema"
        ''
        'Redes:'
        ($redes | ForEach-Object { "  $($_.Adaptador): $($_.Rede) (gateway $($_.Gateway))" })
        ''
        'Colisões com a PoC:'
        $(if ($conflitos.Count) { $conflitos | ForEach-Object { "  $_" } } else { '  nenhuma' })
        ''
        "Chave PÚBLICA (pode mandar): $publica"
    )
    $texto | Set-Content -Encoding UTF8 $Relatorio
    Passo 'Pronto'
    Ok "Relatório salvo na Área de Trabalho: $Relatorio"
    Write-Host 'Mande esse arquivo ao administrador da VPN. Ele não tem nenhum segredo.' -ForegroundColor Cyan
    Write-Host "Chave pública: $publica"
}

function Conectar {
    if (-not (Test-Path $ChavePriv)) { throw 'Rode a etapa Preparar primeiro.' }
    if (-not (Test-Path $WgExe))     { throw 'O WireGuard não está instalado. Rode a etapa Preparar primeiro.' }
    if (-not $Endpoint)      { $script:Endpoint      = (Read-Host 'Endpoint que o administrador da VPN mandou (ex.: 177.1.2.3:51820)').Trim() }
    if (-not $ChaveServidor) { $script:ChaveServidor = (Read-Host 'Chave pública do servidor que o administrador da VPN mandou').Trim() }
    if ($Endpoint -notmatch '^[A-Za-z0-9.\-]+:\d{1,5}$')       { throw "Endpoint inválido: '$Endpoint'" }
    if ($ChaveServidor -notmatch '^[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=$') { throw 'Chave do servidor inválida (confira se copiou inteira).' }

    $conflitos = @(ConferirConflitos)
    if ($conflitos.Count) { $conflitos | ForEach-Object { Falha $_ }; throw 'A rede desta máquina colide com a PoC. Avise o administrador da VPN antes de seguir.' }

    Passo 'Gravando o túnel'
    $privada = (Get-Content $ChavePriv -Raw).Trim()
    @(
        '[Interface]'
        "PrivateKey = $privada"
        "Address = $EnderecoVpn"
        ''
        '[Peer]'
        "PublicKey = $ChaveServidor"
        "Endpoint = $Endpoint"
        "AllowedIPs = $($RedesPoC -join ', ')"
        'PersistentKeepalive = 25'
    ) | Set-Content -Encoding ascii $Conf
    Ok "Configuração em $Conf (pasta só para administradores)"

    if (ServicoDoTunel) {
        Aviso 'Já havia um túnel da PoC; trocando pelo novo'
        & $WgExe /uninstalltunnelservice $Tunel
        for ($i = 0; $i -lt 20 -and (ServicoDoTunel); $i++) { Start-Sleep -Milliseconds 500 }
    }
    & $WgExe /installtunnelservice $Conf
    for ($i = 0; $i -lt 30; $i++) {
        $s = ServicoDoTunel
        if ($s -and $s.Status -eq 'Running') { break }
        Start-Sleep -Milliseconds 500
    }
    if ((ServicoDoTunel).Status -ne 'Running') { throw 'O túnel não subiu. Veja o log no app do WireGuard.' }
    Ok 'Túnel ligado (fica como serviço do Windows e volta sozinho depois de reiniciar)'

    Passo 'Atalhos na Área de Trabalho'
    @(
        "full address:s:$Servidor"
        "username:s:$UsuarioRdp"
        'prompt for credentials:i:1'
        'authentication level:i:2'
    ) | Set-Content -Encoding ascii (Join-Path $Desktop 'SRV-WIN (RDP).rdp')
    $atalho = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path $Desktop 'SRV-WIN Arquivos.lnk'))
    $atalho.TargetPath = "\\$Servidor\Arquivos"
    $atalho.Save()
    Ok "'SRV-WIN (RDP)' e 'SRV-WIN Arquivos' criados"

    Testar
}

function Testar {
    $saida = @("VPN PoC - teste em $(Get-Date -Format 'dd/MM/yyyy HH:mm') ($env:COMPUTERNAME)")
    Passo 'Serviço do túnel'
    $s = ServicoDoTunel
    if ($s -and $s.Status -eq 'Running') { Ok 'Rodando'; $saida += 'Túnel: rodando' } else { Falha 'Não está rodando'; $saida += 'Túnel: PARADO'; $saida | Set-Content -Encoding UTF8 (Join-Path $Desktop 'VPN-PoC-teste.txt'); return }

    Passo 'Portas do SRV-WIN pelo túnel'
    foreach ($porta in 445, 3389) {
        $ok = Test-NetConnection $Servidor -Port $porta -InformationLevel Quiet -WarningAction SilentlyContinue
        $nome = if ($porta -eq 445) { 'arquivos (445)' } else { 'área de trabalho remota (3389)' }
        if ($ok) { Ok $nome } else { Falha $nome }
        $saida += "$($nome): $(if ($ok) { 'ok' } else { 'FALHOU' })"
    }

    Passo 'Handshake com o servidor'
    $hs = & $Wg show $Tunel latest-handshakes 2>$null
    $epoch = if ($hs) { [long](($hs -split "`t")[-1]) } else { 0 }
    if ($epoch -gt 0) {
        $seg = [long]((Get-Date).ToUniversalTime() - [datetime]'1970-01-01').TotalSeconds - $epoch
        Ok "último handshake há $seg s"; $saida += "Handshake: há $seg s"
    } else { Falha 'nenhum handshake ainda (porta fechada, IP errado ou chave errada)'; $saida += 'Handshake: NENHUM' }

    Passo 'Latência até o SRV-WIN (20 pings)'
    try {
        $r = Test-Connection $Servidor -Count 20 -ErrorAction Stop
        $ms = $r | Measure-Object -Property ResponseTime -Minimum -Average -Maximum
        $lat = 'mín {0} / méd {1:N0} / máx {2} ms' -f $ms.Minimum, $ms.Average, $ms.Maximum
        Ok $lat; $saida += "Latência: $lat"
    } catch { Aviso 'sem resposta ao ping (pode estar bloqueado no servidor)'; $saida += 'Latência: sem resposta ao ping' }

    $saida | Set-Content -Encoding UTF8 (Join-Path $Desktop 'VPN-PoC-teste.txt')
    Write-Host "`nResultado salvo em $(Join-Path $Desktop 'VPN-PoC-teste.txt') (pode mandar ao administrador da VPN)." -ForegroundColor Cyan
}

function Remover {
    Passo 'Removendo o túnel da PoC'
    if (ServicoDoTunel) { & $WgExe /uninstalltunnelservice $Tunel; Ok 'Túnel desligado e removido' } else { Ok 'Não havia túnel' }
    if (Test-Path $Pasta) { Remove-Item $Pasta -Recurse -Force; Ok 'Chave e configuração apagadas' }
    foreach ($f in 'SRV-WIN (RDP).rdp', 'SRV-WIN Arquivos.lnk') {
        $p = Join-Path $Desktop $f
        if (Test-Path $p) { Remove-Item $p -Force }
    }
    Ok 'Atalhos apagados (os relatórios .txt ficam)'
    if ($DesinstalarWireGuard) {
        $app = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like 'WireGuard*' } | Select-Object -First 1
        if ($app) {
            Start-Process msiexec.exe -ArgumentList "/x $($app.PSChildName) /qn" -Wait
            Ok 'WireGuard desinstalado'
        } else { Aviso 'Não achei o WireGuard instalado' }
    }
}

# ---- menu ----
if (-not $Etapa) {
    Write-Host 'VPN PoC - cliente remoto' -ForegroundColor Cyan
    Write-Host '  1) Preparar  (instalar e gerar o relatório)'
    Write-Host '  2) Conectar  (com os dados que o administrador da VPN mandar)'
    Write-Host '  3) Testar'
    Write-Host '  4) Remover'
    $Etapa = @{ '1' = 'Preparar'; '2' = 'Conectar'; '3' = 'Testar'; '4' = 'Remover' }[(Read-Host 'Escolha').Trim()]
    if (-not $Etapa) { Falha 'Opção inválida'; return }
    if ($Etapa -eq 'Remover') { $DesinstalarWireGuard = ((Read-Host 'Desinstalar o WireGuard também? (s/n)').Trim() -eq 's') }
}

try {
    switch ($Etapa) {
        'Preparar' { Preparar }
        'Conectar' { Conectar }
        'Testar'   { Testar }
        'Remover'  { Remover }
    }
} catch {
    Falha $_.Exception.Message
}
