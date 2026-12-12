# NAT da rede interna (versão B)

Como os endereços são traduzidos entre a rede interna, a rede de casa e a internet na PoC. Lido do OPNsense pela API
e das conexões ativas em 12/12/2026. Classes: [V] verificado · [D] declarado · [I] inferido.

## Resumo
Em casa, a rede interna passa por **dois NATs** para chegar à internet (NAT duplo). O primeiro é o OPNsense e o
segundo é o roteador de casa. **O túnel do WireGuard não passa por NAT nenhum** dentro da PoC: o SRV-WIN vê o
cliente remoto pelo IP de túnel dele.

```
            INTERNET
               │  IP público
     ┌─────────┴──────────┐
     │  roteador de casa  │  NAT nº 2: 10.0.77.0/24 → IP público
     │  10.0.77.1         │  + redirecionamento fixo UDP 51820 → 10.0.77.43 (único)
     └─────────┬──────────┘
REDE DE CASA 10.0.77.0/24
               │  WAN 10.0.77.43
     ┌─────────┴──────────┐
     │  OPNsense          │  NAT nº 1: 172.20.77.0/24 → 10.0.77.43 (NAT de saída automático)
     │  LAN 172.20.77.1   │  WireGuard 10.99.77.1/24: roteado, sem NAT
     └─────────┬──────────┘
REDE INTERNA 172.20.77.0/24
     ├─ SRV-WIN   .10
     ├─ PC Bruno  .20 (cabo)
     └─ PC Lucas  .23 (cabo)
```

## OPNsense [V]

| Tipo de NAT | Configuração | O que faz |
|---|---|---|
| **Saída (source NAT)** | modo **automático** ("Automatic Source NAT rule generation") | gera as 2 regras abaixo |
| Regra automática 1 | origem `LAN net` + loopback → qualquer destino, **porta 500** · interface WAN · traduz para o endereço da WAN · **porta de origem fixa** | só IPsec/ISAKMP (padrão do OPNsense; a PoC não usa) |
| Regra automática 2 | origem `LAN net` + loopback → qualquer destino · interface WAN · traduz para o endereço da WAN · porta de origem **aleatória** | **toda a saída da rede interna** |
| Redirecionamento de porta (destination NAT) | nenhum criado; só as 2 regras automáticas "Anti-Lockout" (LAN → OPNsense 80/443, sem tradução) | nada de fora chega à rede interna por redirecionamento |
| NAT 1:1 | **nenhum** | os IPs .20/.23 da rede de casa não apontam para a rede interna (ver "Em aberto") |
| NPTv6 | nenhum | sem IPv6 na PoC |

**Conferido nas conexões ativas:** as saídas do SRV-WIN (.10), do PC Bruno (.20) e do PC Lucas (.23) aparecem
traduzidas para **10.0.77.43**, com outra porta de origem. Exemplo: 172.20.77.23:62644 → 10.0.77.43:46374 → um site na
443.

### A rede do túnel (10.99.77.0/24) não entra no NAT automático
O modo automático só cria regras para a `LAN net`. A rede do WireGuard (`WG_POC`) **não é traduzida**, e isso é o
que a PoC quer:
- **O cliente remoto só manda pelo túnel o que é da PoC.** O script põe `AllowedIPs = 10.99.77.0/24, 172.20.77.0/24`
  (túnel dividido). A internet dele continua saindo pela casa dele; o túnel nunca precisa sair para a internet.
- **Cliente remoto → SRV-WIN é roteado, sem NAT.** O SRV-WIN vê a origem **10.99.77.2** (o `remoto1`). Por isso o
  firewall do Windows libera 10.99.77.0/24 pelo IP real, e o log do OPNsense mostra quem é quem.
- A resposta volta sem configurar nada: o gateway do SRV-WIN é o OPNsense, que conhece 10.99.77.0/24.
- [I] Se um dia o túnel tiver que levar a internet do cliente (`AllowedIPs = 0.0.0.0/0`), aí sim é preciso uma regra
  de NAT de saída para 10.99.77.0/24 (modo "Hybrid").

## Roteador de casa [V]
- NAT normal de todo roteador doméstico: 10.0.77.0/24 → IP público.
- **Um único redirecionamento:** UDP 51820 → 10.0.77.43 (WAN do OPNsense), fixo, criado no utilitário do roteador
  (Fase 8). RDP (3389) e SMB (445) **não** são redirecionados: só se chega a eles pelo túnel.
- Não é CGNAT: a WAN do roteador é o próprio IP público.

## Os três caminhos

| Caminho | NATs | Como passa |
|---|---|---|
| Rede interna → internet | **2** | OPNsense (→ 10.0.77.43) + roteador de casa (→ IP público) · `tracert`: 172.20.77.1 → 10.0.77.1 → operadora |
| Cliente remoto → SRV-WIN | **1 na entrada** (o redirecionamento da 51820), **0 dentro do túnel** | IP público:51820 → roteador → 10.0.77.43:51820 → WireGuard → 10.99.77.2 → 172.20.77.10 (roteado) |
| Rede de casa → rede interna | — | **não existe**: o roteador de casa não tem rota para 172.20.77.0/24 e o OPNsense não tem redirecionamento nem NAT 1:1. É o isolamento do desenho B |
| PCs → Proxmox (10.0.77.18) | 0 | sai pelo **Wi-Fi** dos PCs, direto na rede de casa (rota mais específica que a padrão do cabo) |

## O NAT duplo atrapalha?
Não, na PoC:
- **Saída:** dois NATs de saída funcionam sem ajuste (teste de internet ok nos dois PCs; o SRV-WIN também sai, pelas conexões ativas). O custo é
  menos de 1 ms.
- **Entrada:** precisa do redirecionamento no roteador de casa, que já existe. Sem ele o cliente remoto fica em
  "Handshake did not complete".
- [I] **O que não funcionaria e não é usado:** abrir porta automaticamente (UPnP/NAT-PMP) a partir da rede interna;
  o pedido não chega ao roteador de casa.

## No trabalho
**Um NAT só.** A ONT fica em bridge e entrega o IP fixo direto na WAN do OPNsense, que faz:
- NAT de saída automático da LAN (o mesmo de aqui);
- a UDP 51820 chega direto na WAN, sem redirecionamento em outro aparelho (a regra de firewall na WAN basta);
- túnel roteado, sem NAT, do mesmo jeito (o servidor vê o IP de túnel de cada usuário).

## Em aberto [D]
- **NAT 1:1 para os PCs.** Com o cabo na rede interna, os endereços .20/.23 da rede de casa deixaram de existir.
  Opção do plano (Fase 4): IP virtual 10.0.77.20/.23 na WAN do OPNsense + NAT 1:1 ↔ 172.20.77.20/.23, com regras na
  WAN só para as origens e portas necessárias. A outra opção é uma reserva no roteador de casa para o Wi-Fi dos PCs.
  Decisão pendente.
