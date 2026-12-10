# Plano — PoC em casa da VPN do trabalho (OPNsense VM212 + WireGuard)

Criado em 09/12/2026 (-03), revisado no mesmo dia com o briefing do trabalho ("VPN para acesso remoto aos serviços do
servidor Windows"). **Só plano: nada foi alterado.**
Classes: [V] verificado · [D] declarado · [I] inferido · [?] desconhecido.

> **Versão A (rede única, modelo 1a).** Existe uma versão alternativa com duas redes (interna atrás do OPNsense e
> externa = casa): [`versao-b-duas-redes.md`](versao-b-duas-redes.md).

---

## 1. O que a PoC precisa provar (vindo do briefing)
No trabalho: um **Windows Server 2016** (i5-7400, 8 GB), sem suporte a partir de **jan/2027**, que precisa ser acessado
de fora por VPN. As prioridades são praticidade, desempenho e segurança. Regras fixas do briefing:
- a VPN fica **fora** do servidor Windows (nada de RRAS);
- **nunca** RDP 3389 ou SMB 445 abertos para a internet;
- permissão mínima: cada usuário só acessa o serviço de que precisa, nunca a rede inteira.

A PoC responde, com medição e não com opinião:
1. **Borda 1a** (caixa de VPN dentro da LAN + uma porta encaminhada no roteador atual): funciona e dá para manter?
2. **Regras por usuário** no OPNsense ("usuário A só acessa a porta X do servidor Y"): ficam simples de montar e de auditar?
3. **Borda 1b** (OPNsense como firewall/roteador de um segmento): o que muda na prática? (parcial, ver Fase 7)
4. **Overlay** (Tailscale como subnet router), que já existe em casa: latência e velocidade comparadas com o WireGuard.
5. Revogação: tirar um usuário corta o acesso na hora?

## 2. Quem faz o papel de quem
| No trabalho | Na PoC em casa |
|---|---|
| Windows Server 2016 (servidor protegido) | **PC Bruno 10.0.77.20** (SMB já usado pelos backups; RDP se a edição permitir, ver D6) |
| "O resto da rede" (que o usuário VPN **não** pode ver) | **PC Lucas 10.0.77.23** + todos os CTs |
| Caixa de borda (mini PC N100) | VM212 OPNsense 26.7, WAN 10.0.77.43 |
| Roteador da empresa | AirPort 10.0.77.1 (IP público direto, **não é CGNAT** [V 24/10 e 28/10]) |
| Usuários remotos | `usuario-a` = iPhone Lucas no 4G · `usuario-b` = notebook do trabalho (no 4G/hotspot) |
| Overlay | Tailscale do host (subnet router 10.0.77.0/24, `NoSNAT: false` [V]) |

## 3. Estado de hoje [V 09/12/2026]
- VM212: WAN `vtnet1` 10.0.77.43/24 (vmbr0), gw .1, DNS .33. LAN `vtnet0` 192.168.1.1 na `vmbr1` (ponte **sem placa**),
  com DHCP. `onboot: 0`, sem snapshot. `blockpriv`/`blockbogons` da WAN já removidos.
- O host só tem uma porta cabeada (`nic0`); o Wi-Fi está desligado.
- PCs .20/.23 por DHCP do AirPort, com reserva [D]. Dependências dos PCs: cópia SMB dos backups (host → .20, 02:30),
  Wake Center (WoL + SSH vindo do .34), entregas do minerva (CT210). **No modelo 1a nada disso é tocado.**
- A senha root do OPNsense ainda é a de fábrica [D]. O IP público é dinâmico (já mudou uma vez).

## 4. Mudança em relação à primeira versão do plano
A primeira versão trocava o **gateway** dos PCs para o OPNsense. Com o briefing, o modelo principal passa a ser o **1a**,
que é o caso real do trabalho: o roteador continua o mesmo, só há um port forward, e **os PCs não mudam nada na
rede**. O OPNsense faz NAT do túnel para a LAN, e o PC enxerga o acesso vindo do .43.
- Isso elimina os riscos do perfil de rede do Windows, de ICMP redirect, de reply-to e do "VM caiu, PCs sem internet".
- A troca de gateway dos PCs vira a **Fase 7 (opcional)**, uma simulação parcial do 1b.
- O DHCP de verdade (1b completo) continua dependendo do adaptador USB (Fase 8, opcional).

## 5. Decisões pendentes
| # | Decisão | Sugestão |
|---|---|---|
| D1 | Rede do túnel | `10.99.77.0/24`. Conferir se não colide com a rede do trabalho |
| D2 | Usuários | `usuario-a` .2 (iPhone), `usuario-b` .3 (notebook do trabalho) |
| D3 | Matriz de acesso | Ver Fase 3: a → SMB do .20, b → RDP do .20, ninguém → .23/CTs/painel |
| D4 | Túnel dividido ou completo | **Dividido** (`AllowedIPs = 10.99.77.0/24, 10.0.77.20/32`), como seria no trabalho |
| D5 | Prazo da porta aberta | No máximo 48 h, com data de fechamento anotada aqui |
| D6 | RDP no PC Bruno | Conferir a edição (`(Get-CimInstance Win32_OperatingSystem).Caption`): **Home não aceita RDP de entrada**. Se for Home, o teste do `usuario-b` usa SMB ou SSH |
| D7 | Rodar as Fases 7/8 | Só se a PoC principal (Fases 1–6) já tiver respondido o que precisa |

## 6. Exceção à regra "nunca abrir portas no roteador"
- Vale **só** para UDP 51820 → 10.0.77.43, com prazo (D5) e com **autorização explícita no dia**. 3389 e 445 nunca.
- O WireGuard não responde a pacotes sem chave válida, então não aparece em varredura. Antes de abrir: trocar a senha
  root e manter o painel restrito à LAN, como já está.
- O fechamento é obrigatório (Fase 9) e entra no registro com as datas de abertura e de fechamento.

---

## 7. Execução

### Fase 1 — Preparação (sem impacto)
1. `homelab-testar antes`, em segundo plano.
2. **Trocar a senha root** do OPNsense → `/root/credenciais-opnsense.txt` (600).
3. Exportar a configuração (System → Configuration → Backups) → `/root/opnsense-config-antes-poc.xml`.
4. `qm snapshot 212 antes-poc-wg --description "antes da PoC WireGuard"` (`local-lvm` thin, 16% de uso [V]).
5. `qm set 212 --onboot 1` durante a PoC (no 1a, se a VM cair só a VPN para; a casa continua igual).
6. D6: conferir a edição do Windows no PC Bruno pelo SSH do Wake Center (só leitura).
7. Firewall → Settings → Logging: ligar o log do **bloqueio padrão**, para que os acessos negados apareçam.

### Fase 2 — WireGuard no modelo 1a, testado **dentro de casa** (sem porta aberta)
1. VPN → WireGuard → Instances: `wg-poc`, porta 51820, túnel `10.99.77.1/24`, gerar as chaves.
2. Peers: `usuario-a` (10.99.77.2/32) e `usuario-b` (10.99.77.3/32), uma chave por usuário. Ligar o WireGuard.
3. Interfaces → Assignments: `wg0` como `WG_POC`, ativada, sem IP.
4. Firewall → Rules → WAN: `pass` UDP qualquer → "WAN address" porta 51820.
5. **NAT do túnel para a LAN** (Firewall → NAT → Outbound, modo Hybrid): interface WAN, origem 10.99.77.0/24,
   destino 10.0.77.0/24 → "WAN address". Assim o PC responde para o .43 sem precisar de rota nova.
   - No trabalho, a alternativa é uma rota estática no roteador para a rede do túnel. O AirPort não tem essa opção [I],
     por isso a PoC usa NAT. A diferença: o Windows registra o acesso como vindo da caixa; quem é quem fica no log do
     OPNsense.
6. Arquivos dos peers (QR no iPhone, `.conf` no notebook): `Endpoint = 10.0.77.43:51820`, `AllowedIPs` conforme D4.
7. **T1** no Wi-Fi de casa: handshake visível em VPN → WireGuard → Status, e ping em 10.99.77.1.
   - No iPhone, o Tailscale e o WireGuard não ficam ligados ao mesmo tempo (um perfil de VPN por vez).

### Fase 3 — Regras por usuário (o coração da PoC)
Aliases: `SRV_WIN` = 10.0.77.20 · `VPN_A` = 10.99.77.2 · `VPN_B` = 10.99.77.3.
Regras na interface `WG_POC`, todas com log:

| # | Origem | Destino | Porta | Ação |
|---|---|---|---|---|
| 1 | VPN_A | SRV_WIN | TCP 445 (SMB) | pass |
| 2 | VPN_B | SRV_WIN | TCP 3389 (RDP), ou o substituto da D6 | pass |
| 3 | WG net | qualquer | qualquer | block (explícito, para aparecer no log) |

Testes de dentro de casa, com o túnel ligado:
- **T2** `usuario-a` abre o compartilhamento do .20 ✔ · tenta RDP no .20 ✘ · ping no .23 ✘ · painel do OPNsense ✘.
- **T3** `usuario-b` abre RDP no .20 ✔ · SMB no .20 ✘ · qualquer outro destino ✘.
- **T4** cada ✘ aparece no Live View com o IP do usuário. É a "trilha de auditoria" que serve para o trabalho.

### Fase 4 — Abrir a porta (exceção da seção 6; só com o OK do dia)
1. Horário tranquilo, com alguém em casa: ao salvar, o AirPort **reinicia** (~1–2 min sem internet; em 28/10 uma troca
   de WAN derrubou a internet por horas).
2. Utilitário AirPort (Mac M4 ou iPhone) → Rede → Configurações de Porta → UDP público 51820 → 10.0.77.43:51820 →
   Atualizar. [?] Confirmar o caminho exato do menu no macOS 27/iOS.
3. `curl -s ifconfig.me` no host → `Endpoint = <IP público>:51820` nos dois peers.

### Fase 5 — Testes de fora (o cenário real do trabalho)
- **T5** os dois aparelhos no 4G repetem T2/T3, com o mesmo resultado.
- **T6** porta exposta: do 4G, sem VPN, tentar `<IP público>:3389` e `:445` → **fechadas**. Só a 51820 está encaminhada
  (e não responde sem chave).
- **T7** revogação: desligar o peer `usuario-a` → o acesso cai na hora. Religar.
- **T8** desempenho (o upload da operadora, ~47 Mbps, é o teto de qualquer opção):
  - latência: `ping 10.0.77.20` pelo túnel, 50 pacotes, mínima/média/máxima;
  - transferência: copiar o mesmo arquivo de ~200 MB do .20 pelo SMB (`usuario-a`) e anotar MB/s;
  - RDP: impressão subjetiva (fluidez de vídeo/rolagem).

### Fase 6 — Comparar com o overlay (Tailscale já existente, **sem mudar nada**)
- **T9** mesmo aparelho, mesmo 4G, VPN do WireGuard desligada e Tailscale ligado: repetir a latência e a cópia do T8
  até o .20, pelo subnet router do host. Anotar se a conexão ficou direta ou por DERP (`tailscale status` no host).
- Não mexer nas ACLs do tailnet: ele é o acesso real de casa. Comparar ACLs só pela documentação.
- Headscale/NetBird ficam fora da PoC (seriam serviços novos).

Tabela para levar (preencher na execução):

| | WireGuard no OPNsense (1a) | Tailscale (overlay) |
|---|---|---|
| Latência 4G → .20 (mín/méd/máx) | | |
| Cópia SMB 200 MB (MB/s) | | |
| Porta aberta no roteador | sim (UDP 51820) | não |
| Regra por usuário/serviço | regras do OPNsense (Fase 3) | ACLs (não testadas aqui) |
| Revogar usuário | desligar o peer (T7) | tirar do tailnet |
| Tempo de montagem | | já existia |

### Fase 7 (opcional) — Simular parte do 1b: OPNsense como gateway dos PCs
Mostra o OPNsense filtrando também a **saída** dos PCs. Não é o 1b de verdade (os PCs continuam na mesma rede que o
resto). Fica de fora tudo o que a primeira versão já cobria e que só entra se for rodar esta fase:
1. Tunable `net.inet.ip.redirect = 0`. Sem isso, o OPNsense manda ICMP redirect e o Windows pode pular o firewall.
2. NAT de saída (Hybrid): origem `PCS_POC` (.20, .23), destino não 10.0.77.0/24 → WAN address.
3. Regras na WAN: bloqueio de demonstração (com log) + `pass` `PCS_POC` → qualquer, com **reply-to desabilitado**.
4. Nos PCs (PowerShell como administrador), primeiro o Lucas e depois o Bruno, com volta automática em 10 min:
```powershell
$ip = '10.0.77.23'          # no PC Bruno: '10.0.77.20'
$if = (Get-NetIPAddress -IPAddress $ip).InterfaceAlias
Get-NetIPConfiguration -InterfaceAlias $if -Detailed | Out-File "$env:PUBLIC\rede-antes-poc.txt"
Get-NetConnectionProfile | Out-File -Append "$env:PUBLIC\rede-antes-poc.txt"
$dns = (Get-DnsClientServerAddress -InterfaceAlias $if -AddressFamily IPv4).ServerAddresses
$volta = @"
Remove-NetRoute -InterfaceAlias '$if' -DestinationPrefix 0.0.0.0/0 -Confirm:`$false -EA SilentlyContinue
Remove-NetIPAddress -InterfaceAlias '$if' -AddressFamily IPv4 -Confirm:`$false -EA SilentlyContinue
Set-NetIPInterface -InterfaceAlias '$if' -Dhcp Enabled
Set-DnsClientServerAddress -InterfaceAlias '$if' -ResetServerAddresses
ipconfig /renew
"@
Set-Content "$env:PUBLIC\voltar-rede-poc.ps1" $volta
schtasks /create /tn VoltarRedePoC /sc once /st (Get-Date).AddMinutes(10).ToString('HH:mm') /ru SYSTEM /f `
  /tr "powershell -NoProfile -ExecutionPolicy Bypass -File $env:PUBLIC\voltar-rede-poc.ps1"
Remove-NetRoute -InterfaceAlias $if -DestinationPrefix 0.0.0.0/0 -Confirm:$false
Remove-NetIPAddress -InterfaceAlias $if -AddressFamily IPv4 -Confirm:$false
Set-NetIPInterface -InterfaceAlias $if -Dhcp Disabled
New-NetIPAddress -InterfaceAlias $if -IPAddress $ip -PrefixLength 24 -DefaultGateway 10.0.77.43
Set-DnsClientServerAddress -InterfaceAlias $if -ServerAddresses $dns
Get-NetConnectionProfile   # se virou Public: Set-NetConnectionProfile -InterfaceAlias $if -NetworkCategory Private
```
5. Testes: `tracert -d 1.1.1.1` (1º salto .43), o bloqueio aparece no log, o host e os CTs continuam saindo pelo .1;
   **no PC Bruno, perfil Private e a cópia SMB do backup funcionando** (senão a das 02:30 falha); o Wake Center
   continua entrando por SSH. Só então `schtasks /delete /tn VoltarRedePoC /f`.
6. Risco extra desta fase: se a VM212 cair, os PCs ficam sem internet → `onboot=1` e `voltar-rede-poc.ps1`.

### Fase 8 (opcional) — 1b de verdade com o adaptador USB-C → Ethernet 10/100
- O adaptador entra na `vmbr1`, com um cabo até uma **máquina de teste** (nunca o .20/.23). O OPNsense vira o DHCP, o
  gateway e o firewall dela, separados da casa. É o desenho 1b do briefing em miniatura (segmento isolado atrás do
  firewall).
- Limites do 10/100: ~94 Mbps reais para essa máquina e ~11 MB/s em cópias locais. **Não serve para medir desempenho**;
  DHCP, regras, NAT, logs e WireGuard funcionam igual. Para o WireGuard visto de fora o teto continua sendo o upload de
  ~47 Mbps.
- Ao ligar: `lsusb` e `ethtool` (o adaptador testado em 10/12 é um CH397 `1a86:e397`, driver `cdc_ether`, `100Mb/s`);
  conferir que ele **recebe** pacotes, e não só envia; se cair com economia de energia do USB, desligar o autosuspend do
  adaptador. **Plugar e desplugar só com o host desligado**: desplugar com ele ligado reiniciou o host
  ([teste](../docs/teste-adaptador-usb.md)).

### Fase 9 — Encerramento (no prazo D5)
1. **Fechar a porta** no AirPort e conferir que o T5 deixou de conectar.
2. Desligar a instância WireGuard (ou `qm rollback 212 antes-poc-wg` para voltar tudo de uma vez).
3. Se a Fase 7 rodou: `& "$env:PUBLIC\voltar-rede-poc.ps1"` nos dois PCs; conferir o 1º salto .1 e o perfil Private.
4. Se a Fase 8 rodou: tirar o adaptador da `vmbr1` (ele continua plugado; sai do USB só com o host desligado).
5. `onboot` de volta para 0.
6. Exportar a configuração final **sem as chaves privadas** (tirar as `privkey` do XML) para levar como referência.
7. `homelab-testar depois`; apagar o snapshot quando não precisar mais (`qm delsnapshot 212 antes-poc-wg`).

---

## 8. Riscos
1. **Porta esquecida aberta** → prazo D5 e Fase 9.1 obrigatória; o registro só fecha com a porta fechada.
2. **Reinício do AirPort** ao abrir/fechar → horário tranquilo, com alguém em casa.
3. **IP público muda** durante a PoC → atualizar o `Endpoint` (sem DDNS, para não instalar nada novo).
4. **Senha de fábrica** → trocada na Fase 1, antes de qualquer exposição.
5. Fase 7: perfil Public no Windows quebra o backup; ICMP redirect pula o firewall; a VM caída deixa os PCs sem internet
   (tratados na própria fase).

## 9. O que levar para o trabalho (respostas aos [EM ABERTO] e próximos passos do briefing)
- **CGNAT:** comparar o IP da WAN no painel do roteador com o IP de `ifconfig.me`. Se forem iguais, há IP público e a
  borda 1a/1b funciona. Se forem diferentes, ou o IP for 100.64.x–100.127.x, é CGNAT e só o overlay funciona sem pedir
  IP público à operadora.
- **Matriz de acesso:** o modelo da Fase 3 (usuário × servidor × porta) preenchido com os serviços reais (SMB, RDP,
  sistema web) e os usuários reais.
- **Números:** a tabela da Fase 6 (lembrando que o teto em casa é o upload da operadora).
- **Hardware da borda:** mini PC N100 com 2+ portas Intel i226, como no briefing. A PoC usa 2 vCPU de um i5 de notebook,
  então não serve como medida da caixa final.
- **Server 2016:** a PoC não muda isso. Continua valendo planejar a migração ou isolar o servidor até jan/2027.

## 10. Registro (na mesma tarefa da execução)
- `/root/mudancas-homelab.md` (com a exceção da porta: abertura e fechamento).
- `/root/ips-portas-homelab.txt` e `mapa-homelab.html` (mapa.home): VM212 com WireGuard 51820 (temporário), rede
  10.99.77.0/24 e, se rodar, a Fase 7 (gateway dos PCs) e a Fase 8 (adaptador na `vmbr1`).
- `/opt/homelab-memory/services/vm212-opnsense.md`, `docs/dependencies.md`, `docs/network.md`, coleta de inventário;
  memória automática `homelab-vm212-opnsense`.
- Nenhum repositório envolvido, então não há versão nem release.

## 11. Tempo estimado
Fase 1: ~20 min · Fase 2: ~30 min · Fase 3: ~20 min · Fases 4–5: ~30 min · Fase 6: ~15 min · Encerramento: ~20 min
(≈ 2h15). Fase 7: +40 min · Fase 8: +30 min.
