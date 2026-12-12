# Execução da versão B — registro

Andamento das fases do [plano B](../planos/versao-b-duas-redes.md). Classes: [V] verificado · [D] declarado · [?] desconhecido.

## Resumo
| Fase | Estado | Data |
|---|---|---|
| 0 — Antes de montar | Parcial: adaptador USB testado ([teste](teste-adaptador-usb.md)); D5 decidida em 11/12; **D3 (edição do Windows dos PCs) ainda aberta** | 10/12/2026 |
| 1 — Preparação | ✅ Feita | 10/12/2026 |
| 2 — OPNsense para a rede interna | ✅ Feita | 10/12/2026 |
| 3 — Adaptador na `vmbr1` | ✅ Feita, com um **switch só da rede interna** | 12/12/2026 |
| 4–5 — PCs na rede interna | ✅ PC Lucas (.23) e PC Bruno (.20) pelo cabo; Wi-Fi na rede de casa | 12/12/2026 |
| 6 — SRV-WIN | ✅ VM213 **no Proxmox** (D4 revista: não no PC Bruno, nem Hyper-V, nem VirtualBox), 172.20.77.10; os dois PCs abrem SMB e RDP sem VPN | 11–12/12/2026 |
| 7 — WireGuard | ✅ Túnel do cliente remoto fechando (**T5 ok**); acesso ao SRV-WIN testado na Fase 9 | 10–11/12/2026 |
| 8 — Abrir a porta | ✅ UDP 51820 aberta no roteador de casa, **sem prazo** (decisão do responsável); senha root trocada antes | 11/12/2026 |
| 9 — Testes | ✅ Feita: T1 e T3–T10 ok; T2 não se aplica; T11 e T12 retirados (decisão do responsável) | 12/12/2026 |
| 10 — Encerramento | Configuração exportada e documentada; VMs do OPNsense e do SRV-WIN **paradas** com backup avulso; PC Bruno de volta à rede de casa; **redirecionamento da 51820 desativado** no roteador | 12/12/2026 |

## Decisões tomadas em 10/12/2026 [D]
- Versão executada: **B**.
- D2: rede interna `172.20.77.0/24` (OPNsense .1, DHCP .100–.199, reservas .10/.20/.23).
- D8: DNS da rede interna no **Unbound do OPNsense**, resolvendo sozinho; só o domínio `home` vai ao DNS de casa.
- Senha root do OPNsense: mantida a de fábrica nas Fases 1–7 (ambiente de teste); **trocada pelo responsável antes de
  abrir a porta** (11/12).
- D11 (prazo da porta aberta): **sem prazo** (11/12). Fica registrada como exceção até o fim da PoC.
- VM do OPNsense liga sozinha e em primeiro no boot do host (`onboot=1`, ordem 1, 30 s).
- Configuração feita pela **API do OPNsense** (chave de API do root, guardada fora do repositório; apagar na Fase 10).

## Fase 1 [V]
- Checagem do homelab antes de mudar: sem falhas.
- Configuração exportada antes de tudo (fora do repositório) e snapshot `antes-poc-b` da VM.
- `onboot=1`, `startup order=1,up=30`.

## Fase 2 [V]
- LAN `vtnet0`: 192.168.1.1/24 → **172.20.77.1/24**, sem IPv6 (pelo console, opção 2). Nenhuma regra ou alias usava
  192.168.1.x.
- DHCP (dnsmasq): faixa 172.20.77.100–199; reservas por MAC do PC Bruno (.20) e do PC Lucas (.23); anúncios de IPv6
  (RA) desligados. O dnsmasq entrega como gateway e DNS o próprio OPNsense.
- Unbound: resolvendo sozinho + encaminhamento só do domínio `home`. Testado no OPNsense: nomes `.home` resolvem pelo
  DNS de casa; google.com e g1.globo.com pelo Unbound.
- Regra "LAN → qualquer" mantida; NAT de saída automático já cobre 172.20.77.0/24.
- A reserva do PC Lucas usa o MAC registrado. Conferido na Fase 4 (12/12): o IP ficou na placa física e a reserva bateu.

## Decisões tomadas em 11–12/12/2026 [D]
- **D4 revista:** o SRV-WIN vira uma **VM no próprio Proxmox**, na ponte da rede interna, e não uma VM dentro do PC
  Bruno. Motivo: não mexer na placa de rede do PC (o switch virtual do Hyper-V vira `vEthernet`) e deixar o servidor
  ligado independente do PC. No trabalho o servidor também é uma máquina à parte.
- **D5:** Windows Server **2025** Standard Evaluation, em inglês, Core (sem área de trabalho), 2 vCPU, 4 GB, 40 GB.
  Liga só manualmente.
- **PCs com duas placas:** o cabo vai para o switch interno e o **Wi-Fi continua na rede de casa**. Isso substitui o
  plano B de 6.4 (o Wi-Fi já é a saída de emergência) e mantém o acesso dos PCs ao Proxmox. O NAT 1:1 da Fase 4 fica
  para decidir (ver pendências).

## Fase 3 [V 12/12/2026]
- Switch separado ligado no adaptador USB do host. Antes de pôr na ponte, uma captura no adaptador mostrou só o
  tráfego de um PC da rede interna e nada da rede de casa (sem risco de dois servidores DHCP na mesma rede).
- `vmbr1`: `bridge-ports` = adaptador, sem IP no host; IPv6 automático desligado na `vmbr1` e no adaptador. A ponte
  da rede de casa, o IP e a rota do host não mudaram. Adaptador a 100 Mb/s, driver `cdc_ether`, recebendo.

## Fases 4 e 5 [V 12/12/2026]
- Os dois PCs passaram o cabo para o switch interno; o Wi-Fi ficou na rede de casa.
- **Pegadinha:** o Windows não pede IP novo sozinho quando o cabo muda de switch sem perder o sinal, e o OPNsense
  fica calado quando o PC pede de volta o IP antigo da rede de casa. Resolve com `ipconfig /release` e depois
  `ipconfig /renew` na placa de cabo (feito pelo SSH, entrando pelo IP do Wi-Fi).
- PC Lucas → 172.20.77.23 e PC Bruno → 172.20.77.20 pelas reservas; gateway e DNS 172.20.77.1. Perfil da rede do
  cabo: **Private** nos dois. As reservas por MAC bateram (a dúvida da Fase 2 sobre o Hyper-V não se confirmou: o IP
  ficou na placa física).
- **Teste 6.2 nos dois:** nomes de fora e `.home` resolvem; HTTPS de google.com e g1.globo.com sai pelo cabo;
  `tracert` 172.20.77.1 → roteador de casa → operadora. O acesso ao Proxmox sai pelo Wi-Fi (rede de casa, rota mais
  específica), sem configurar nada.
- **Efeito colateral:** os IPs .20/.23 da rede de casa deixam de existir. O que acessa os PCs por eles (ligar pela
  rede, desligar por SSH, cópia de backup) fica sem PC até decidir: reserva para o Wi-Fi no roteador de casa ou o
  NAT 1:1 da Fase 4. O Wake-on-LAN da rede de casa não alcança o switch interno.

Detalhe do NAT (saída, túnel e o NAT duplo de casa): [`nat-rede-interna.md`](nat-rede-interna.md).

## Fase 6 [V 11–12/12/2026]
- VM nova no Proxmox (SeaBIOS, disco SATA, placa e1000 na `vmbr1`), ISO oficial de avaliação da Microsoft.
  Instalação **sem tela** com [`srv-win/`](../srv-win/) (arquivo de respostas + `setup.ps1`), ~45 min.
- Resultado: `SRV-WIN`, 172.20.77.10 fixo, RDP ligado, usuário `vpnteste` sem admin, compartilhamento `Arquivos`
  (vpnteste altera) com `teste-512MB.bin` aleatório e `LEIA-ME.txt`. Firewall do Windows: RDP e arquivos só da rede
  interna e do túnel. Senhas fora do repositório.
- **Teste dos clientes 1 e 2 (como no escritório):** PC Bruno e PC Lucas abrem a 445 e a 3389 do SRV-WIN pelo cabo,
  sem VPN.
- Falta: copiar o arquivo de 512 MB e medir; e o cliente remoto pela VPN (T6–T9).

## Fase 9 — testes [12/12/2026]
| # | Resultado | Como foi conferido |
|---|---|---|
| T1 | ✅ PCs abrem a 445 e a 3389 do SRV-WIN pelo cabo; **RDP e pasta validados na tela** pelo responsável. PC Lucas, como `vpnteste`: lista a pasta e baixa o `teste-512MB.bin` em 47 s = **10,9 MB/s** (teto do adaptador USB de 100 Mb/s, não da rede) | SSH no PC [V] + responsável [D] |
| T2 | ➖ não se aplica: o SRV-WIN ficou no Proxmox (D4 revista) | — |
| T3 | ✅ a rede de casa não alcança a rede interna: sem rota (vai para o roteador de casa e morre) e, **mesmo forçando a rota pelo OPNsense**, a WAN bloqueia (regra padrão de bloqueio, no log) | host e um CT da rede de casa [V] |
| T4 | ✅ de fora, TCP 3389, 445 e 51820 no IP público **não respondem** (3 sondas no Brasil, 100% de perda); as mesmas sondas alcançam um site de controle (0% de perda) | Globalping [V] |
| T5 | ✅ (11/12) | — |
| T6 | ✅ o cliente remoto copiou o `teste-512MB.bin` pelo túnel a **~11 MB/s** (≈ 90 Mb/s, medido no Windows dele), praticamente igual à cópia dentro da rede interna. A estimativa do plano (teto ~47 Mb/s de upload) ficou abaixo do real. O caminho dele não passa pelo adaptador USB (o SRV-WIN e o OPNsense conversam dentro do Proxmox). **SHA-256 da cópia bate** com o original | relato do cliente remoto [D] + contador do WireGuard [V] |
| T7 | ✅ RDP do cliente remoto no SRV-WIN como `vpnteste`, **só em TCP** (UDP 3389 fechada por decisão do responsável): o cliente remoto ficou **satisfeito com a fluidez** | log do firewall [V] + relato [D] |
| T8 | ✅ do túnel, **bloqueados e no log com 10.99.77.2**: painel do OPNsense 172.20.77.1:80, PC Bruno 172.20.77.20 nas portas 445, 443 e 80 (o cliente remoto confirmou que `\\172.20.77.20` não abre). `https://10.0.77.43` também não abre para o cliente remoto, mas **nem chega ao túnel** (nada no log): o script dele só manda pelo túnel 10.99.77.0/24 e 172.20.77.0/24, então a rede de casa já fica fora pela rota do próprio cliente; se ele forçasse a rota, a regra 90 bloquearia [I]. Na rede interna, 172.20.77.1 e 10.0.77.43 abrem o painel, como esperado | log do firewall [V] + relato [D] |
| T9 | ✅ `ping -n 50 172.20.77.10`: **pela VPN** (outro estado → SP) 0% de perda, mín **31 ms**, méd **44 ms**, máx **181 ms**; **dentro da rede interna** (PC no cabo) 0% de perda, < 1 ms. Os 31 ms são a distância + as duas operadoras; o pico de 181 ms é variação isolada (a média ficou perto do mínimo), provavelmente do Wi-Fi ou da internet do lado dele [I] | relato [D] |
| T10 | ✅ com o cliente remoto num `ping -t`: peer `remoto1` **desligado às 02:14:18** → nenhum pacote do túnel entra mais e os pings dele caem (confirmado por ele). **Religado** e handshake às **02:15:44**, pings passando de novo. Ao religar, foi preciso **ligar o peer de novo à instância** `wg-poc` (ver pegadinhas) | API do OPNsense + log do firewall [V] + relato [D] |

SHA-256 do `teste-512MB.bin` (para conferir a cópia do cliente remoto):
`3CAAFE3CB1D0833B593D6375984EC7B58AC573E11EEED1D3EA084CA5B4BAE35A`

## Fase 10 — encerramento [12/12/2026]
Decisão do responsável: **parar as VMs, sem apagar nada**, e guardar um backup de cada uma.
- Configuração final do OPNsense exportada antes de parar: documentada em [`config-opnsense.md`](config-opnsense.md),
  com a versão sanitizada em [`../opnsense/`](../opnsense/) (a completa, com chaves, fica só no Proxmox) [V].
- VM do OPNsense e VM do SRV-WIN **paradas** (desligamento normal; o Windows Server ignorou o sinal do Proxmox com
  ninguém logado e foi desligado pelo responsável), sem iniciar sozinhas no boot do host (`onboot=0`) [V].
- Backup de cada VM parada, **avulso e protegido**: fora do backup diário (que deixou de incluí-las) e fora do rodízio
  de versões, então nada o apaga sozinho. Conferência automática no Proxmox ao terminar [D: em andamento].
- PC Bruno: cabo de volta no switch de casa, com o IP de sempre (.20) [V]. PC Lucas desligado.
- **Porta fechada:** o redirecionamento UDP 51820 foi **desativado** pelo responsável no Utilitário AirPort (a entrada
  continua cadastrada, desligada) [V leitura da configuração do roteador]. Nada da internet chega mais ao OPNsense.
- Ainda ligado: o adaptador na `vmbr1` (sem efeito com as VMs paradas). O peer `remoto1` ficou configurado dentro da VM
  parada.
- **Pegadinha:** o Windows Server não desliga pelo botão de desligar (ACPI) na tela de login, com ninguém logado; o
  desligamento pelo hipervisor espera e falha. Desligar de dentro (`shutdown /s /t 0`) ou instalar o agente do
  hipervisor.

## Fase 7 — lado do OPNsense [V]
- WireGuard ligado; instância `wg-poc`, porta UDP 51820, túnel `10.99.77.1/24`, chaves geradas no próprio OPNsense
  (a privada não sai de lá). Dispositivo `wg0` atribuído como **WG_POC** e ativado.
- Aliases: `SRV_WIN` = 172.20.77.10 · `PCS` = .20/.23 · `REMOTO1` = 10.99.77.2 · `PORTAS_SRV` = 445, 3389.
- Regras (todas com log; no log aparecem pela descrição "PoC B 1" = 10/20, "PoC B 2" = 30, "PoC B 3" = 90):

| Interface | # | Regra | Estado |
|---|---|---|---|
| WAN | 5 | UDP qualquer → endereço da WAN:51820 | ativa (a porta está encaminhada no roteador desde 11/12, Fase 8) |
| WG_POC | 10 | REMOTO1 → SRV_WIN, TCP 445 e 3389 | ativa |
| WG_POC | 20 | REMOTO1 → SRV_WIN, ICMP echo | ativa |
| WG_POC | 30 | REMOTO1 → PCS, TCP 3389 | **desativada até a D3** |
| WG_POC | 90 | qualquer → qualquer: block | ativa |

- Conferido no OPNsense: `wg0` no ar com 10.99.77.1, escutando na 51820, regras carregadas no firewall.
- 11/12: chegou o `VPN-PoC-relatorio.txt` do cliente remoto (Windows 11 Pro; nenhuma colisão de rede com a PoC).
  Peer `remoto1` cadastrado com a chave pública dele, IP de túnel `10.99.77.2/32` [V carregado no `wg show`, aguardando
  o primeiro handshake].

## Fase 8 [V 11/12/2026]
- 1ª tentativa: **NAT-PMP** (o pedido que um videogame faz para abrir porta), feito em nome do OPNsense. O roteador
  de casa (AirPort) **aceitou o pedido mas não encaminhou**: o cliente remoto ficou em "Handshake did not complete".
  Prova com sondas externas (Globalping, 3 no Brasil): uma porta de controle pedida pelo próprio aparelho de destino
  recebeu os pacotes; a 51820, pedida em nome do OPNsense, não recebeu nenhum. Ou seja, a falha era do nosso lado, não
  da rede do cliente.
- Solução: **redirecionamento fixo** no Utilitário AirPort (UDP 51820 → WAN do OPNsense). O roteador reinicia ao salvar
  (~1–2 min sem internet em casa) e o redirecionamento sobrevive a reinícios.
- **T5 ✅:** logo depois, o OPNsense registrou o handshake do `remoto1`, vindo do IP público da casa do cliente remoto,
  com o tráfego de keepalive subindo.
- Só UDP 51820. 3389 e 445 continuam fechadas para a internet (conferido no T4); pela WAN, a página do OPNsense só aceita
  a rede de casa.
- **No trabalho não vale:** lá o OPNsense é a borda e recebe o IP fixo direto (bridge na ONT); não há NAT-PMP no meio.

## Pegadinhas encontradas (valem para o trabalho)
- **Desligar um peer no OPNsense também o tira da instância.** Ao religar só o "Enabled", ele não volta a carregar: é
  preciso marcá-lo de novo na instância (VPN → WireGuard → Instances → Peers) e aplicar. Para suspender alguém por pouco
  tempo, prefira bloquear o IP de túnel dele numa regra; para revogar de vez, desligar o peer.
- **Ao revogar, derrubar também as conexões abertas** do IP de túnel (Firewall → Diagnostics → States). Sem o peer
  nenhum pacote dele entra, mas as entradas antigas ficam na tabela até expirar.
- **RDP usa também UDP 3389** (mais fluido); liberar só TCP 3389 funciona, mas força o RDP para TCP. No trabalho,
  liberar TCP **e** UDP 3389 para o servidor.
- O painel do OPNsense abre para **qualquer** máquina da LAN (172.20.77.1). No trabalho, restringir a página de
  administração aos IPs de quem administra.
- PC que troca o cabo de rede sem desligar: `ipconfig /release` + `/renew`, senão fica com o IP antigo (o OPNsense
  não responde ao pedido de um IP de outra rede).
- Não confiar em NAT-PMP/UPnP para a porta da VPN: o roteador pode aceitar o pedido e não encaminhar. Redirecionamento
  fixo, e testar de fora (sondas externas) antes de chamar o cliente remoto.
- **Console, opção 2 ("Set interface IP address"):** responder "não" à pergunta "enable the DHCP server on LAN"
  **apaga as faixas de DHCP do dnsmasq** daquela interface. Recriar a faixa logo depois (ou trocar o IP pela página).
- **Atribuir o `wg0` pela API nova não ativa a interface:** ela fica criada mas desligada. Foi preciso marcar
  "Enable" em Interfaces → WG_POC (página clássica).
- O shell do root no console do OPNsense é o **csh**: comandos com `for`/`2>/dev/null` precisam de `sh -c '…'`.
- Não usar `grep -r` em `/var/unbound`: trava lendo arquivos especiais.
