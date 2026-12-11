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
| 7 — WireGuard | ◐ Lado do OPNsense pronto; falta o peer `remoto1` (chave pública do cliente remoto, gerada pelo script) | 10/12/2026 |
| 8 — Abrir a porta | ⏸ Só com autorização no dia | — |
| 9–10 | ⏸ | — |

## Decisões tomadas em 10/12/2026 [D]
- Versão executada: **B**.
- D2: rede interna `172.20.77.0/24` (OPNsense .1, DHCP .100–.199, reservas .10/.20/.23).
- D8: DNS da rede interna no **Unbound do OPNsense**, resolvendo sozinho; só o domínio `home` vai ao DNS de casa.
- Senha root do OPNsense: **mantida a de fábrica por ser ambiente de teste**. Pelo plano, ela tem que ser trocada
  **antes de abrir a porta** (Fase 8).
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
- Falta: cadastrar o peer `remoto1` quando chegar a chave pública do cliente remoto (`VPN-PoC-relatorio.txt`).

## Pegadinhas encontradas (valem para o trabalho)
- **Console, opção 2 ("Set interface IP address"):** responder "não" à pergunta "enable the DHCP server on LAN"
  **apaga as faixas de DHCP do dnsmasq** daquela interface. Recriar a faixa logo depois (ou trocar o IP pela página).
- **Atribuir o `wg0` pela API nova não ativa a interface:** ela fica criada mas desligada. Foi preciso marcar
  "Enable" em Interfaces → WG_POC (página clássica).
- O shell do root no console do OPNsense é o **csh**: comandos com `for`/`2>/dev/null` precisam de `sh -c '…'`.
- Não usar `grep -r` em `/var/unbound`: trava lendo arquivos especiais.
