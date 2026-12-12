# Plano alternativo (versão B) — duas redes: INTERNA atrás do OPNsense e EXTERNA = rede de casa

Criado em 09/12/2026 (-03). **Executado a partir de 10/12/2026**: o andamento real está em
[`docs/execucao-versao-b.md`](../docs/execucao-versao-b.md). Onde a execução mudou o plano, o texto abaixo traz
**[revisto]**; a principal mudança é o **SRV-WIN como VM no Proxmox** (não dentro do PC Bruno, nem no Hyper-V, nem no
VirtualBox). Testes e validações na rede de casa, para levar ao trabalho.
A versão A (rede única, modelo 1a) continua em [`versao-a-rede-unica.md`](versao-a-rede-unica.md).
Classes: [V] verificado · [D] declarado · [I] inferido · [?] desconhecido.

---

## 0. Regra de ouro desta versão
**A rede interna nunca pode ficar sem acessar sites comuns (google.com, g1.globo.com etc.).** Todas as fases terminam
com o teste de internet (seção 6) e só seguem se ele passar. Existe um plano B físico de 1 minuto (seção 6.4).

## 1. O que muda em relação à versão A
- Na versão A, o OPNsense só recebia a VPN e os PCs ficavam na rede de casa. Aqui o OPNsense passa a ser o **roteador,
  firewall, DHCP, DNS e VPN de uma rede separada**, que é o desenho **1b** do briefing (o mais seguro).
- Um **Windows Server de verdade** faz o papel do servidor do trabalho: **[revisto]** a VM `srv-win` roda **no Proxmox**
  (VM213), ligada direto na ponte da rede interna. O plano original era uma VM dentro do PC Bruno (Hyper-V ou
  VirtualBox); ver D4.
- Na PoC, o OPNsense é uma VM do Proxmox porque é teste. **No trabalho, ele vai num aparelho exclusivo, nunca numa VM
  dentro do Windows Server** ([`docs/borda-do-trabalho.md`](../docs/borda-do-trabalho.md)).
- **Três clientes**, decididos em 09/12:
  - **cliente 1:** PC Bruno, dentro da rede interna e **sem VPN** (funcionário no escritório);
  - **cliente 2:** PC Lucas, dentro da rede interna e **sem VPN**;
  - **cliente 3:** **cliente remoto**, uma máquina em outro estado, pela internet com **WireGuard** (usuário remoto). É o
    único cliente VPN e o teste mais próximo do caso real.
- Como o cliente remoto está fora, **a porta UDP 51820 precisa ser aberta no AirPort**. Isso é uma exceção à regra do
  homelab (seção 7, Fase 8).

## 2. Topologia

```
INTERNET
  └─ cliente 3 = cliente remoto (outro estado) ──WireGuard UDP 51820──▶ IP público da casa (AirPort encaminha → 10.0.77.43)

REDE EXTERNA = casa 10.0.77.0/24 (AirPort .1, CTs, Pi-hole)
  │
  └─ iMac/Proxmox ── nic0 ─ vmbr0 ─ [WAN 10.0.77.43] OPNsense VM212 [LAN 172.20.77.1] ─ vmbr1 ─ adaptador USB ─┐
                                                                                                              │
REDE INTERNA 172.20.77.0/24 (DHCP, DNS, firewall e VPN = OPNsense)                                switch interno
  ├─ VM srv-win     172.20.77.10 (IP fixo)       — "Windows Server do trabalho", VM213 **no Proxmox**, na vmbr1  [revisto]
  ├─ PC Lucas       172.20.77.23 (reserva DHCP)  — cliente 2, sem VPN (cabo) ───────────────────────────────────┤
  ├─ PC Bruno       172.20.77.20 (reserva DHCP)  — cliente 1, sem VPN (cabo) ───────────────────────────────────┘
  └─ túnel WireGuard 10.99.77.0/24                — cliente remoto = 10.99.77.2

[revisto] Os PCs têm duas placas: o **cabo** vai para o switch interno e o **Wi-Fi** continua na rede de casa.
```

- **"O Proxmox na rede interna":** o host fica **ligado fisicamente** às duas redes (é ele que hospeda o OPNsense), mas
  **sem IP na rede interna**. Com IP nas duas redes e o encaminhamento de pacotes que o Tailscale já liga, o host viraria
  um atalho que pula o firewall. O acesso ao host continua pelo 10.0.77.18, como hoje.
- Rede interna em `172.20.77.0/24`, no lugar da `192.168.1.0/24` atual da LAN do OPNsense. A 192.168.1.x é comum demais e
  colide com redes de hotel/casa/escritório quando o cliente da VPN está fora. Os finais .20/.23 repetem os de hoje,
  para facilitar.

## 3. Material físico
| Item | Observação |
|---|---|
| Adaptador USB-C → Ethernet | **Testado em 10/12/2026** ([`docs/teste-adaptador-usb.md`](../docs/teste-adaptador-usb.md)): hub USB-C com chip CH397, **10/100**, driver do próprio Linux. Funciona (91–93 Mb/s, 0% de perda sob carga), mas os dois PCs **dividem ~94 Mbps** de internet (hoje a linha dá ~530). **[revisto]** O SRV-WIN fica dentro do Proxmox e **não passa** pelo adaptador. Medido: ~11 MB/s nas cópias dentro da rede interna e pela VPN (T1, T6) |
| Switch pequeno não gerenciável | Para o adaptador, o PC Bruno e o PC Lucas (**em uso desde 12/12**). **Etiquetar "REDE INTERNA"**: se alguém ligar este switch no switch de casa, dois DHCPs disputam a rede da casa inteira |
| Cabos | Do iMac até o switch interno e do switch até os PCs. [?] Distância física entre o iMac e os PCs |

## 4. O que depende dos PCs hoje, e como fica [D `docs/dependencies.md`, V no código de `homelab-copia-windows.py`]
| Dependência | Como funciona hoje | Na rede interna |
|---|---|---|
| Cópia dos backups (02:30) | host → WoL em 10.0.77.255 → SMB 445 no 10.0.77.20 → desliga o PC por SSH (pelo CT204) | SMB e SSH: **mantidos pelo 1:1 NAT** (abaixo). WoL: **quebra** (ver D7) |
| Wake Center | CT204 → WoL + SSH 22 em .20/.23 | SSH mantido pelo 1:1 NAT; WoL quebra (D7) |
| Entregas do minerva | worker do host → PC do dono | mantido pelo 1:1 NAT, liberando o .18 nas portas que o worker usa [?] conferir quais |
| Tailscale → PCs | host faz SNAT e fala com .20/.23 | só nas portas liberadas para o .18 [?] o usuário usa isso hoje? |

**1:1 NAT (BINAT) para nada fora do OPNsense precisar mudar:** o OPNsense assume 10.0.77.20 e 10.0.77.23 na WAN (IP
virtual) e traduz 1:1 para 172.20.77.20 e 172.20.77.23. O script de backup, o Wake Center e o minerva continuam falando
com 10.0.77.20/.23 **sem mudar uma linha**. Na WAN, só entra o que for liberado por origem:
- 10.0.77.18 (host) → .20/.23 TCP 445 e 22 (+ as portas do minerva);
- 10.0.77.34 (CT204, Wake Center) → .20/.23 TCP 22;
- todo o resto da rede de casa → **bloqueado**. É isso que prova o isolamento.

As reservas .20/.23 no AirPort continuam valendo, e o AirPort não entrega esses IPs para mais ninguém.

## 5. Decisões pendentes
| # | Decisão | Sugestão |
|---|---|---|
| D1 | Adaptador 10/100 ou gigabit | **Decidido: 10/100**, testado e aprovado para a PoC (10/12). Gigabit (USB 3, chip RTL8153 ou AX88179) só se os PCs forem usados normalmente durante dias de teste. |
| D2 | Rede interna | **Decidido (10/12):** `172.20.77.0/24` (OPNsense .1, DHCP .100–.199, reservas .20/.23; o SRV-WIN usa .10 fixo) |
| D3 | Edição do Windows dos PCs | Conferir em cada um (`(Get-CimInstance Win32_OperatingSystem).Caption`). **Home não aceita RDP de entrada nem tem Hyper-V.** O PC Lucas tem Hyper-V, então provavelmente é Pro [I] |
| D4 | Onde roda a VM srv-win | **Decidido (11/12) [revisto]: VM no Proxmox** (VM213, ponte `vmbr1`), e não no PC Bruno. Assim nada muda na placa de rede do PC e o servidor não depende do PC ligado. A sugestão original era Hyper-V (switch "Externo") ou VirtualBox em ponte no PC Bruno; nenhum dos dois foi usado |
| D5 | Sistema da VM srv-win | **Decidido (11/12):** Windows Server **2025** Standard de avaliação (180 dias), em inglês, Core (sem área de trabalho); 2 vCPU, 4 GB, **40 GB**. Instalação sem tela com [`srv-win/`](../srv-win/). A sugestão original era o 2016, o mais parecido com o do trabalho |
| D6 | Máquina do cliente remoto | **Respondida em 09/12:** Windows (**11 Pro**, pelo relatório de 11/12); faixa de IP da rede dele sem colisão com a PoC (relatório de 11/12); ele tem **acesso total** (instala e desinstala). Configuração **por script** ([`cliente-remoto/`](../cliente-remoto/), ver Fase 7): a etapa Preparar devolve a versão do Windows e a faixa de IP e já avisa se colide com 172.20.77.x/10.99.77.x |
| D11 | Prazo da porta 51820 aberta | **Decidido (11/12): sem prazo** até o fim da PoC (decisão do responsável); fecha na Fase 10. A sugestão era no máximo 72 h |
| D12 | IP público dinâmico | A operadora já trocou o IP uma vez. Teste curto: mandar o IP do dia ao cliente remoto. Teste de vários dias: DDNS (plugin `os-ddclient` do OPNsense; seria um item novo, por isso fica como decisão) |
| D7 | WoL durante o teste | (a) aceitar: PC Bruno fica ligado à noite ou a cópia do backup falha e avisa no Discord; (b) acordar pelo OPNsense (Services → Wake on LAN) ou com `etherwake -i vmbr1 <MAC>` no host, à mão; (c) mudar o script para também mandar o WoL pela `vmbr1` (repo homelab-scripts, versão nova). Sugestão: **(b)** para testes curtos, **(c)** se o teste durar dias |
| D8 | DNS da rede interna | **Decidido (10/12):** Unbound do OPNsense **resolvendo sozinho**, com só o domínio `home` encaminhado ao Pi-hole .33. Se o Pi-hole cair, só os nomes .home param; google.com continua |
| D9 | Monitoramento | 2 monitores no Kuma que já existe: ping 10.0.77.43 e TCP 10.0.77.20:445 (pelo 1:1) → Discord. Avisa se a rede interna cair |
| D10 | No fim | Voltar os cabos (a rede interna some) ou manter por um prazo |

## 6. Garantia de internet na rede interna
### 6.1 Por desenho
- A regra padrão da LAN do OPNsense (**LAN → qualquer: pass**) fica como está. As restrições vêm **acima** dela e só
  para o que for testar (nunca bloquear HTTP/HTTPS/DNS de saída).
- DNS independente do Pi-hole (D8). NAT de saída automático para 172.20.77.0/24 (os PCs saem como .20/.23 pelo 1:1).
- VM212 com `onboot: 1` e ordem de boot 1 (`--startup order=1,up=30`), para subir primeiro depois de um reinício do host.
- OPNsense sem atualização automática durante o teste (atualizar reinicia o firewall).

### 6.2 Teste de internet (rodar em **cada** PC e na VM srv-win ao fim de **cada** fase)
```powershell
Resolve-DnsName google.com; Resolve-DnsName g1.globo.com; Resolve-DnsName wake.home
Test-NetConnection google.com -Port 443; Test-NetConnection g1.globo.com -Port 443
tracert -d -h 3 1.1.1.1    # 1º salto 172.20.77.1, 2º 10.0.77.1
```
Mais: abrir google.com e g1.globo.com no navegador. Se falhar, **parar a fase e voltar** (6.4).

### 6.3 O que o desenho não evita (honestamente)
- **Reinício do host ou queda da VM212** = rede interna sem internet até o OPNsense voltar (~2–3 min com `onboot`).
- **Adaptador USB desconectado** = rede interna isolada. Ele é o ponto único de falha.
- **Adaptador ligado mas sem receber** (visto uma vez, na primeira conexão): a rede interna fica sem DHCP. A Fase 3
  e o início de cada sessão de testes conferem isso.
- Para isso existe o plano B, e o Kuma avisa (D9).

### 6.4 Plano B (≈1 min por PC)
1. Tirar o cabo do PC do switch interno e ligar no switch de casa. O PC pega o IP de sempre (.20/.23) do AirPort pela
   reserva, porque os PCs **continuam em DHCP o tempo todo**: nada fica fixo no Windows.
2. Se a VM212 estiver no ar, **desativar o IP virtual 1:1 daquele PC** no OPNsense, senão dá conflito de IP com o .20/.23
   real.
3. `ipconfig /renew` se o Windows demorar a perceber.

---

## 7. Execução (cada fase termina com o teste da seção 6.2 quando houver PC na rede interna)

### Fase 0 — Antes de comprar e montar (só leitura)
1. D3: edição do Windows nos dois PCs (pelo SSH do Wake Center).
2. [?] Quais portas o worker do minerva usa para entregar nos PCs (ler `docs/projetos.md` e o doc do CT210).
3. [?] Se o acesso aos PCs pelo Tailscale é usado hoje.
4. D5: conferir a imagem de avaliação disponível do Windows Server.

### Fase 1 — Preparação (sem impacto)
1. `homelab-testar antes`, em segundo plano.
2. **Trocar a senha root** do OPNsense → `/root/credenciais-opnsense.txt` (600).
3. Exportar a configuração → `/root/opnsense-config-antes-poc-b.xml`; `qm snapshot 212 antes-poc-b`.
4. `qm set 212 --onboot 1 --startup order=1,up=30`.

### Fase 2 — Preparar o OPNsense para a rede interna (nada ligado ainda)
1. LAN `vtnet0`: 192.168.1.1/24 → **172.20.77.1/24** (console, opção 2, ou Interfaces → LAN). Primeiro checar se há
   regra/alias usando 192.168.1.x. Pelo console, responder "não" a "enable the DHCP server" apaga a faixa do dnsmasq:
   recriá-la no passo 2 ([execução](../docs/execucao-versao-b.md)).
2. DHCP (dnsmasq, que já é o usado): faixa .100–.199, gateway e DNS 172.20.77.1, reservas por MAC: PC Bruno
   `02:00:00:00:00:20` → .20, PC Lucas `02:00:00:00:00:23` → .23 (se o IP estiver no vEthernet do Hyper-V, usar o MAC
   dele; conferir na Fase 4) **[revisto]** não foi preciso: o IP ficou na placa física e as reservas bateram, srv-win → .10 (MAC da VM, na Fase 6).
3. Unbound: modo resolvedor; Query Forwarding do domínio `home` → 10.0.77.33 (D8).
4. Sem IPv6 na LAN (o resto do homelab também não usa).
5. Confirmar a regra padrão "LAN → qualquer: pass" e o NAT de saída automático cobrindo 172.20.77.0/24.

### Fase 3 — Ligar o adaptador na `vmbr1` (mudança no host)
1. Conferir o adaptador → `lsusb` (`1a86:e397`), `ip -br link` (nome `enx…`), `ethtool enx…` (100 Mb/s), driver
   `cdc_ether` (modo ECM). **Não** trocar para o modo NCM: ele se desconecta sozinho.
1a. **Conferir que ele recebe** (contagem de pacotes recebidos sobe em 10 s; comando no
   [teste](../docs/teste-adaptador-usb.md)). Se não sobe, reiniciar o USB pelo `authorized` (sem desplugar) e conferir
   de novo. Repetir esta checagem no começo de cada sessão de testes e depois de cada reinício do host.
2. Diff + `.bak` de `/etc/network/interfaces`; em `vmbr1`: `bridge-ports enx…` (**sem endereço IP**); `ifreload -a`.
   Conferir que o `vmbr0` e o 10.0.77.18 não mudaram.
3. `/etc/sysctl.d/90-sem-ipv6.conf`: incluir `accept_ra=0`/`autoconf=0` para `vmbr1` e para o `enx…`, para o host não
   pegar endereço da rede interna.
4. Ligar o switch interno no adaptador (sem nenhum PC ainda) e conferir o link.
5. Se o adaptador cair por economia de energia do USB, desligar o autosuspend dele.

### Fase 4 — PC Lucas entra na rede interna (primeiro, o menos crítico)
1. Trocar o cabo do PC para o switch interno. `ipconfig /renew` → 172.20.77.23.
2. **Teste de internet 6.2.** Se falhar → plano B.
3. 1:1 NAT do .23: IP virtual 10.0.77.23 na WAN + regra 1:1 ↔ 172.20.77.23; regras na WAN (origem .18 e .34 → 22/445),
   com **reply-to desabilitado**. Testes: o Wake Center entra por SSH; a partir de outro aparelho da casa (iPhone/CT
   qualquer) o .23 **não** responde.
4. O Windows vai ver uma rede nova (gateway diferente): conferir o perfil (`Get-NetConnectionProfile`) e deixar
   **Private**.

### Fase 5 — PC Bruno entra na rede interna
1. Mesmo roteiro da Fase 4, com o .20.
2. **Teste do backup pelo caminho real:** a partir do host, montar `//10.0.77.20/homelab-backup` e gravar/apagar um arquivo
   de teste (o mesmo que o `homelab-copia-windows.py` faz), e o SSH do CT204 (`quser`). Conferir também a cópia das
   02:30 na manhã seguinte.
3. D7: preparar o WoL escolhido.

### Fase 6 — VM srv-win **[revisto: no Proxmox, VM213]**
1. Criar a VM (D4/D5) **no Proxmox**, com a placa na ponte `vmbr1` (rede interna), IP fixo 172.20.77.10. *(Original:
   VM no PC Bruno com rede em ponte na placa do PC e reserva .10 por MAC.)*
2. No Windows Server: nome `SRV-WIN`, compartilhamento `Arquivos` (com uns arquivos de teste, incluindo um de ~200 MB; na execução, 512 MB aleatórios),
   RDP ligado, usuário de teste `vpnteste` sem admin.
3. **Teste de internet 6.2** na VM.
4. **Teste dos clientes 1 e 2 (como no escritório):** o PC Bruno e o PC Lucas abrem `\\172.20.77.10\Arquivos` e
   entram por RDP na VM, sem VPN.
5. *(Só valia para a VM no PC Bruno, não usada:* com Hyper-V e switch "Externo", a placa do PC passaria a ser um
   `vEthernet`, e seria preciso conferir de novo o IP .20, o perfil Private e o backup.)

### Fase 7 — WireGuard para o cliente remoto (ainda sem porta aberta)
1. **Script do cliente remoto** ([`cliente-remoto/`](../cliente-remoto/): `cliente-wireguard.ps1` + `VPN-PoC.cmd`; ele dá duplo clique no `.cmd`
   e escolhe no menu):
   - **Preparar:** instala o WireGuard (winget, ou o MSI oficial com a assinatura conferida), gera as chaves **na máquina
     dele** e salva `VPN-PoC-relatorio.txt` na Área de Trabalho, com a versão do Windows, as redes e as colisões com a
     PoC e a **chave pública**. Ele manda só esse arquivo. A chave privada nunca sai da máquina dele (pasta
     `C:\ProgramData\VPN-PoC`, só administradores), e é assim que deve ser no trabalho também.
   - **Conectar:** pede o Endpoint e a chave pública do servidor, grava o túnel, liga como serviço do Windows (volta
     sozinho depois de reiniciar), cria os atalhos "SRV-WIN (RDP)" e "SRV-WIN Arquivos" e roda o Testar.
   - **Testar:** túnel rodando, portas 445/3389 do SRV-WIN, último handshake, 20 pings → `VPN-PoC-teste.txt` na Área de
     Trabalho (cobre T5, T6/T7 em parte e T9).
   - **Remover:** apaga o túnel, a chave e os atalhos; opcionalmente desinstala o WireGuard (Fase 10).
   - [revisto] Usado pelo cliente remoto em 11/12: relatório recebido e túnel fechado (T5).
2. VPN → WireGuard: instância `wg-poc`, porta 51820, túnel `10.99.77.1/24`; peer `remoto1` = 10.99.77.2/32 com a chave
   pública dele. Atribuir `wg0` como `WG_POC`.
3. WAN: `pass` UDP qualquer → WAN address:51820 (o cliente remoto vem da internet, então a origem é qualquer).
4. Regras em `WG_POC` (com log), aliases `SRV_WIN` = .10, `PCS` = .20/.23:

| # | Origem | Destino | Porta | Ação |
|---|---|---|---|---|
| 1 | remoto1 | SRV_WIN | TCP 445 (arquivos), TCP 3389 (RDP) e ICMP echo (ping do teste de latência) | pass |
| 2 | remoto1 | PCS | TCP 3389 (só nos PCs em que a D3 permitir) | pass |
| 3 | WG net | qualquer | qualquer | block (explícito, aparece no log) |

5. Não é preciso NAT do túnel para a LAN: os PCs e a VM têm o OPNsense como gateway, então a resposta volta pelo
   caminho certo.
6. Windows Firewall da VM (e dos PCs, se houver RDP neles): liberar 445/3389 e ICMP echo vindos de `10.99.77.0/24`. As regras padrão
   "Sub-rede local" não aceitam o túnel.
7. Configuração que o script grava do lado do cliente remoto (para referência; ele não precisa digitar nada):
```
[Interface]
PrivateKey = (já gerada na máquina dele)
Address = 10.99.77.2/32

[Peer]
PublicKey = <chave pública da instância wg-poc>
Endpoint = <IP público da casa>:51820
AllowedIPs = 10.99.77.0/24, 172.20.77.0/24   # túnel dividido: a internet dele continua saindo pela casa dele
PersistentKeepalive = 25
```
8. Mandar a ele, depois da Fase 8: o IP público com `:51820` e a chave pública da instância `wg-poc` (as duas não são
   segredo). Ele roda o Conectar e usa os atalhos, entrando como `SRV-WIN\vpnteste`.

### Fase 8 — Abrir a porta (exceção à regra "nunca abrir portas no roteador")
- **Autorização explícita no dia**, só UDP 51820 → 10.0.77.43, com o prazo da D11. 3389 e 445 **nunca**.
- Antes de abrir: senha root trocada (Fase 1) e painel do OPNsense restrito à LAN de casa, como já está.
- O WireGuard não responde a pacotes sem chave válida, então não aparece em varredura de porta.
1. Horário combinado com o cliente remoto e com alguém em casa: ao salvar, o AirPort **reinicia** e fica ~1–2 min sem
   internet **na casa e na rede interna**. Avisar antes, porque isso é uma queda curta prevista na regra de ouro.
2. Utilitário AirPort (Mac M4 ou iPhone) → Rede → Configurações de Porta → UDP público 51820 → 10.0.77.43:51820 →
   Atualizar. **[revisto]** Feito pelo responsável no Utilitário AirPort em 11/12; antes, a tentativa por NAT-PMP não
   funcionou (ver o registro da execução).
3. **Teste de internet 6.2** nos PCs e na VM, logo depois do reinício.
4. `curl -s ifconfig.me` no host → passar o IP ao cliente remoto (D12).

### Fase 9 — Testes com os três clientes
| # | Quem | Teste | Esperado |
|---|---|---|---|
| T1 | clientes 1 e 2 | `\\172.20.77.10\Arquivos` e RDP no SRV-WIN, sem VPN | ✔ (acesso de escritório) |
| T2 | cliente 1 (Windows do PC Bruno) | o mesmo, enquanto a VM está no próprio PC | **[revisto] não se aplica**: a VM ficou no Proxmox |
| T3 | aparelho da casa (iPhone/CT) | `172.20.77.x` e SMB/RDP em 10.0.77.20/.23 | ✘ a rede interna fica fechada para a rede de casa (só .18/.34 passam pelo 1:1) |
| T4 | cliente remoto **sem** VPN | `<IP público>:3389` e `:445` | ✘ fechadas, só a 51820 está encaminhada |
| T5 | cliente remoto **com** VPN | handshake em VPN → WireGuard → Status | ✔ e o último handshake recente |
| T6 | cliente remoto com VPN | abrir `Arquivos` e copiar o arquivo de teste (na execução: 512 MB) | ✔ e anotar MB/s (estimativa: upload da operadora, ~47 Mbps; **medido: ~11 MB/s ≈ 90 Mb/s**) |
| T7 | cliente remoto com VPN | RDP no SRV-WIN como `vpnteste` (e nos PCs, se a D3 permitir) | ✔ e anotar a impressão de fluidez |
| T8 | cliente remoto com VPN | painel do OPNsense, `172.20.77.1`, CTs `10.0.77.x` | ✘ e aparece no log com 10.99.77.2 |
| T9 | cliente remoto | `ping 172.20.77.10`, 50 pacotes | anotar mín/méd/máx (outro estado → SP) |
| T10 | OPNsense | desligar o peer `remoto1` | o acesso dele cai na hora; religar |
| T11 | clientes 1 e 2 | teste de internet 6.2 **durante** T6/T7 | **[revisto] retirado** (decisão do responsável, 12/12) |
| T12 | todos | uso simultâneo: clientes 1 e 2 e o cliente remoto no SRV-WIN ao mesmo tempo | **[revisto] retirado** (decisão do responsável, 12/12) |

### Fase 10 — Encerramento (D10)
1. **Fechar a porta** no AirPort (de novo ~1–2 min sem internet) e confirmar com o cliente remoto que o túnel parou de conectar.
   Desligar o peer `remoto1`.
2. Voltar os cabos dos PCs para o switch de casa (plano B, 6.4) e **remover os IPs virtuais 1:1** antes disso.
3. VM srv-win **[revisto]**: desligar ou apagar a VM213 no Proxmox (só com OK), e a ISO e as senhas guardadas fora do
   repositório. Nada a desfazer no PC Bruno.
4. Host: tirar o `enx…` da `vmbr1` (voltar o `.bak` de `/etc/network/interfaces`) e o trecho de `vmbr1` do sysctl;
   apagar os `.bak` só depois de conferir.
5. OPNsense: `qm rollback 212 antes-poc-b` ou manter a configuração; `onboot` de volta para 0; tirar os monitores do
   Kuma.
6. Exportar a configuração final **sem chaves privadas** para levar ao trabalho.
7. `homelab-testar depois`; conferir a cópia de backup da noite seguinte (WoL normal de novo).

---

## 8. Riscos
| Risco | Tratamento |
|---|---|
| Rede interna sem internet (VM/host/adaptador) | onboot + ordem de boot, Kuma (D9), plano B 6.4 |
| Switch interno ligado no switch de casa | etiqueta; seria DHCP duplo na casa inteira |
| Backup das 02:30 falha (WoL) | D7 |
| Perfil Public no Windows quebra SMB/SSH | conferir Private nas Fases 4/5/6 |
| Conflito de IP ao voltar um PC para casa com o 1:1 ativo | desativar o IP virtual primeiro (6.4) |
| Host com IP na rede interna vira atalho | não dar IP ao host na `vmbr1`; RA desligado |
| Uso do dia a dia lento com o 10/100 | D1 |
| Adaptador ligado sem receber | checagem da Fase 3 (1a) no início de cada sessão; reset do USB pelo sistema |
| Porta 51820 esquecida aberta | prazo D11 e fechamento obrigatório na Fase 10 |
| Chave do cliente remoto vazar | ele gera a chave na própria máquina; revogar = desligar o peer (T10) |
| IP público muda no meio do teste | D12 |

## 9. Registro (na execução)
- `/root/mudancas-homelab.md`; `/root/ips-portas-homelab.txt` (rede interna, IPs virtuais .20/.23 no OPNsense, 51820);
  `mapa-homelab.html` → mapa.home (rede interna nova, VM srv-win, túnel).
- `/opt/homelab-memory`: `services/vm212-opnsense.md`, `docs/network.md`, `docs/ipam.md`, `docs/dependencies.md`
  (backup/Wake/minerva passam pelo OPNsense), inventário; memória automática `homelab-vm212-opnsense`.
- Se a D7 for (c): versão nova do homelab-scripts (SemVer, CHANGELOG, tag, release).

## 10. Tempo estimado
Fases 1–3: ~1 h · Fases 4–5: ~40 min · Fase 6: ~1h30 (instalação do Windows Server; na execução, ~45 min sem tela no Proxmox, fora o download) · Fases 7–8: ~1 h (depende da agenda do cliente remoto) · Fase 9: ~1 h ·
Encerramento: ~30 min.
