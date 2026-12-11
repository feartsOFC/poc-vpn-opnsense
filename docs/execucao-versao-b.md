# Execução da versão B — registro

Andamento das fases do [plano B](../planos/versao-b-duas-redes.md). Classes: [V] verificado · [D] declarado · [?] desconhecido.

## Resumo
| Fase | Estado | Data |
|---|---|---|
| 0 — Antes de montar | Parcial: adaptador USB testado ([teste](teste-adaptador-usb.md)); D3 (edição do Windows dos PCs) e D5 ainda abertas | 10/12/2026 |
| 1 — Preparação | ✅ Feita | 10/12/2026 |
| 2 — OPNsense para a rede interna | ✅ Feita | 10/12/2026 |
| 3 — Adaptador na `vmbr1` | ⏸ Esperando um **switch só da rede interna** (o adaptador não pode ir no switch de casa: seria DHCP duplo) | — |
| 4–6 — PCs e VM SRV-WIN | ⏸ Depende da Fase 3 | — |
| 7 — WireGuard | ✅ Túnel do cliente remoto fechando (**T5 ok**); acesso ao SRV-WIN espera as Fases 5–6 | 10–11/12/2026 |
| 8 — Abrir a porta | ✅ UDP 51820 aberta no roteador de casa, **sem prazo** (decisão do responsável); senha root trocada antes | 11/12/2026 |
| 9–10 | ⏸ | — |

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
- [?] A reserva do PC Lucas usa o MAC registrado; conferir na Fase 4 (com Hyper-V o Windows pode sair por outro MAC).

## Fase 7 — lado do OPNsense [V]
- WireGuard ligado; instância `wg-poc`, porta UDP 51820, túnel `10.99.77.1/24`, chaves geradas no próprio OPNsense
  (a privada não sai de lá). Dispositivo `wg0` atribuído como **WG_POC** e ativado.
- Aliases: `SRV_WIN` = 172.20.77.10 · `PCS` = .20/.23 · `REMOTO1` = 10.99.77.2 · `PORTAS_SRV` = 445, 3389.
- Regras (todas com log):

| Interface | # | Regra | Estado |
|---|---|---|---|
| WAN | 5 | UDP qualquer → endereço da WAN:51820 | ativa (a porta **não** está encaminhada no roteador) |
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
- Só UDP 51820. 3389 e 445 continuam fechadas para a internet; a página do OPNsense só aceita a rede de casa.
- **No trabalho não vale:** lá o OPNsense é a borda e recebe o IP fixo direto (bridge na ONT); não há NAT-PMP no meio.

## Pegadinhas encontradas (valem para o trabalho)
- Não confiar em NAT-PMP/UPnP para a porta da VPN: o roteador pode aceitar o pedido e não encaminhar. Redirecionamento
  fixo, e testar de fora (sondas externas) antes de chamar o cliente remoto.
- **Console, opção 2 ("Set interface IP address"):** responder "não" à pergunta "enable the DHCP server on LAN"
  **apaga as faixas de DHCP do dnsmasq** daquela interface. Recriar a faixa logo depois (ou trocar o IP pela página).
- **Atribuir o `wg0` pela API nova não ativa a interface:** ela fica criada mas desligada. Foi preciso marcar
  "Enable" em Interfaces → WG_POC (página clássica).
- O shell do root no console do OPNsense é o **csh**: comandos com `for`/`2>/dev/null` precisam de `sh -c '…'`.
- Não usar `grep -r` em `/var/unbound`: trava lendo arquivos especiais.
