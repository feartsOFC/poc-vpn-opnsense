# Configuração final do OPNsense (PoC versão B)

Exportada em 12/12/2026 pela API do OPNsense 26.7 (Sistema → Configuração → Backups), logo antes de parar a VM. Tudo
abaixo foi lido desse arquivo [V].

| Arquivo | Onde fica |
|---|---|
| [`opnsense/config-final-poc-b.sanitizada.xml`](../opnsense/config-final-poc-b.sanitizada.xml) | **No repositório.** Sem segredos: chaves do WireGuard, senha do root, chaves de API, certificado da página e histórico de revisões trocados por `REMOVIDO`; nomes e MACs trocados por exemplos |
| Exportação completa | **Só no Proxmox**, fora do git (permissão 600). Tem a chave privada do servidor WireGuard e a senha do root |

**Para levar ao trabalho:** o XML sanitizado serve de **referência** (o que configurar e onde), não de backup para
restaurar: sem as chaves, o WireGuard não sobe. No trabalho as chaves e as senhas são geradas de novo, no aparelho de
lá.

## Interfaces
| Interface | Dispositivo | Endereço | Função |
|---|---|---|---|
| WAN | `vtnet1` | 10.0.77.43/24, gateway `WAN_GW` 10.0.77.1 (sem monitoramento) | rede de casa. No trabalho: IP fixo da operadora (ONT em bridge) |
| LAN | `vtnet0` | **172.20.77.1/24**, sem IPv6 | rede interna |
| WG_POC (`opt1`) | `wg0` | 10.99.77.1/24 (vem da instância WireGuard) | túnel da VPN |

- DNS do próprio OPNsense: 10.0.77.33 (DNS da casa). Fuso: UTC. Usuários: só o `root`.
- Na WAN, o bloqueio de redes privadas e "bogons" está **desligado**: a WAN fica numa rede privada (10.0.77.0/24).
  No trabalho, com IP público na WAN, **ligar os dois**.

## DHCP (dnsmasq, só na LAN)
- Faixa **172.20.77.100–199**; o gateway e o DNS entregues são o próprio OPNsense.
- Reservas: PC Bruno → **.20**, PC Lucas → **.23** (pelo MAC da placa de cabo). O SRV-WIN usa **.10 fixo**, configurado
  no Windows, fora da faixa.
- Não é "autoritativo" (`authoritative: 0`): por isso ele não responde a um PC que pede de volta um IP de outra rede, e
  o PC precisa de `ipconfig /release` + `/renew` ao trocar de rede (ver pegadinhas no registro da execução). No trabalho,
  vale ligar "authoritative" na LAN para o PC receber a negativa na hora e pedir um IP novo.
- Anúncio de IPv6 (RA) desligado. O DNS do dnsmasq fica na porta 53053 (sem uso); quem responde DNS na 53 é o Unbound.

## DNS (Unbound)
- Resolve sozinho, na porta 53, sem DNSSEC.
- Um encaminhamento: domínio `home` → 10.0.77.33 (o DNS da casa), para os nomes internos do homelab. No trabalho,
  trocar pelo domínio e pelo DNS internos de lá, se houver.

## WireGuard
| Item | Valor |
|---|---|
| Instância | `wg-poc`, porta UDP **51820**, túnel 10.99.77.1/24, rotas automáticas ligadas |
| Peer | `remoto1`, IP de túnel **10.99.77.2/32**, chave pública vinda do relatório do cliente remoto |
| Chaves | a privada do servidor foi gerada no próprio OPNsense e nunca saiu de lá; a do cliente, na máquina dele |

Cada usuário novo = um peer com um IP de túnel próprio (/32) + uma regra própria em WG_POC. O peer **precisa estar
marcado na instância**: desligar um peer o tira dela (pegadinha do T10).

## Aliases
| Nome | Tipo | Conteúdo |
|---|---|---|
| `SRV_WIN` | host | 172.20.77.10 |
| `PCS` | host | 172.20.77.20, 172.20.77.23 |
| `REMOTO1` | host | 10.99.77.2 |
| `PORTAS_SRV` | porta | 445, 3389 |

## Regras de firewall
| Interface | Ordem | Ação | Regra | Log |
|---|---|---|---|---|
| WAN | 5 | pass | UDP qualquer → endereço da WAN, porta 51820 (WireGuard) | sim |
| WAN | (antiga) | pass | TCP 10.0.77.0/24 → endereço da WAN, porta 443 (página, só a rede de casa) | não |
| LAN | 1 / 11 | pass | LAN → qualquer (IPv4 e IPv6), as regras padrão | não |
| WG_POC | 10 | pass | `REMOTO1` → `SRV_WIN`, TCP `PORTAS_SRV` ("PoC B 1") | sim |
| WG_POC | 20 | pass | `REMOTO1` → `SRV_WIN`, ICMP echo ("PoC B 1") | sim |
| WG_POC | 30 | **desligada** | `REMOTO1` → `PCS`, TCP 3389 ("PoC B 2", esperando a D3) | sim |
| WG_POC | 90 | block | túnel → qualquer coisa ("PoC B 3") | sim |

Todo o resto que chega pela WAN cai no bloqueio padrão do OPNsense. A regra da página na WAN (443) é da configuração
de antes da PoC, feita na página clássica. No trabalho, a página **não** deve abrir pela WAN.

## NAT
- Saída: **automática** (LAN → endereço da WAN). Sem redirecionamento de porta, sem NAT 1:1, sem NPTv6.
- O túnel não passa por NAT: o SRV-WIN vê o cliente remoto como 10.99.77.2. Detalhes em
  [`nat-rede-interna.md`](nat-rede-interna.md).

## O que mudar ao levar para o trabalho
1. WAN com o IP fixo e o gateway da operadora; ligar o bloqueio de redes privadas e bogons; tirar a regra da página
   na WAN.
2. LAN e DHCP com a faixa de lá (172.20.77.0/24 continua uma boa escolha se não colidir), DHCP "authoritative".
3. Gerar chaves novas da instância e um peer por usuário, cada um com a sua regra e o seu alias.
4. Página de administração só para os IPs de quem administra.
5. RDP: liberar **TCP e UDP 3389** para o servidor (na PoC ficou só TCP, por decisão do responsável).
6. Fuso America/Sao_Paulo (o log fica no horário local).
