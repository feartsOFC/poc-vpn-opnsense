# PoC VPN — OPNsense + WireGuard

Prova de conceito, montada num homelab Proxmox, da VPN de acesso remoto ao servidor Windows do trabalho. Ela compara
os desenhos de borda **1a** (caixa de VPN dentro da LAN) e **1b** (OPNsense como firewall/roteador de uma rede
separada) e testa as regras por usuário.

> Nomes de pessoas e MACs são **exemplos** (PC Bruno, PC Lucas, cliente remoto); os IPs são os da rede de teste.
>
> **Estado: PoC executada (v1.0.0, 12/12/2026).** Versão B montada e testada em 10–12/12/2026. Resultado em
> [Resultados](#resultados); registro completo em [`docs/execucao-versao-b.md`](docs/execucao-versao-b.md). Ambiente de teste
> desligado depois dos testes (VMs paradas, com backup; porta da VPN fechada no roteador).

## Resultados
A versão **B** (1b: OPNsense como firewall, roteador, DHCP, DNS e VPN de uma rede interna separada) funcionou:

| O que se queria provar | Resultado |
|---|---|
| Funcionário no escritório acessa o servidor sem VPN | ✅ arquivos e RDP pelo cabo (T1) |
| Usuário remoto acessa o servidor pela VPN | ✅ túnel WireGuard de outro estado (T5); cópia a **~11 MB/s** com o arquivo íntegro (T6); RDP **fluido** (T7); ping **44 ms** de média, 0% de perda (T9) |
| O usuário remoto só alcança o que a regra dele libera | ✅ firewall, roteador e PCs bloqueados e registrados no log com o IP de túnel dele (T8) |
| Nada além da VPN exposto na internet | ✅ RDP (3389) e arquivos (445) fechados de fora, conferido com sondas externas (T4) |
| Rede de casa (a "rede externa") não entra na rede interna | ✅ nem forçando a rota (T3) |
| Cortar um usuário na hora | ✅ desligar o peer corta o acesso em segundos (T10) |

Para levar ao trabalho: [`docs/config-opnsense.md`](docs/config-opnsense.md) (configuração e o que mudar),
[`docs/nat-rede-interna.md`](docs/nat-rede-interna.md) (NAT, que lá é único) e as **pegadinhas** no fim do
[registro da execução](docs/execucao-versao-b.md). A versão A ficou só no papel.

## Conteúdo
| Caminho | O que é |
|---|---|
| [`docs/contexto-trabalho.md`](docs/contexto-trabalho.md) | Briefing do trabalho: objetivo, Server 2016 sem suporte em jan/2027, opções avaliadas e regras obrigatórias |
| [`planos/versao-a-rede-unica.md`](planos/versao-a-rede-unica.md) | **Versão A (1a):** OPNsense dentro da rede de casa, só uma porta encaminhada, PCs sem mudança; comparação com o Tailscale |
| [`planos/versao-b-duas-redes.md`](planos/versao-b-duas-redes.md) | **Versão B (1b):** rede **interna** atrás do OPNsense (DHCP, DNS, firewall, VPN) com PC Bruno, PC Lucas e a VM SRV-WIN; cliente remoto (outro estado) pelo WireGuard |
| [`docs/execucao-versao-b.md`](docs/execucao-versao-b.md) | **Registro da execução** da versão B: o que já foi feito, decisões tomadas e pegadinhas encontradas |
| [`docs/config-opnsense.md`](docs/config-opnsense.md) | **Configuração final do OPNsense** explicada (interfaces, DHCP, DNS, WireGuard, aliases, regras, NAT) e o que mudar no trabalho; XML sanitizado em [`opnsense/`](opnsense/) |
| [`docs/nat-rede-interna.md`](docs/nat-rede-interna.md) | **NAT da rede interna:** o que o OPNsense e o roteador de casa traduzem, o NAT duplo daqui × o NAT único do trabalho |
| [`docs/borda-do-trabalho.md`](docs/borda-do-trabalho.md) | **Recomendação para o trabalho:** firewall/VPN num **aparelho exclusivo**, nunca numa VM dentro do Windows Server; entrada da internet por cabo ou fibra (SFP) |
| [`docs/teste-adaptador-usb.md`](docs/teste-adaptador-usb.md) | Teste do adaptador USB → Ethernet da rede interna (10/12): funciona a 100 Mb/s, com uma checagem de recepção antes de cada sessão |
| [`srv-win/`](srv-win/) | Instalação sem tela do SRV-WIN (Windows Server 2025 de avaliação): arquivo de respostas e `setup.ps1` |
| [`cliente-remoto/`](cliente-remoto/) | Script do cliente Windows: instala o WireGuard, gera a chave **na própria máquina**, conecta, testa e remove |

## Versão B em uma figura
```
INTERNET ── cliente remoto (outro estado) ──WireGuard UDP 51820──▶ IP público ─ AirPort ─▶ OPNsense WAN 10.0.77.43
REDE DE CASA 10.0.77.0/24 (externa)                                         │
REDE INTERNA 172.20.77.0/24 ◀── LAN 172.20.77.1 (DHCP/DNS/firewall) ────────┘
  (switch próprio + adaptador USB do Proxmox; o Wi-Fi dos PCs fica na rede de casa)
  ├─ VM SRV-WIN .10  ("Windows Server", no Proxmox)
  ├─ PC Bruno   .20  cliente 1, sem VPN
  └─ PC Lucas   .23  cliente 2, sem VPN
```

## Script do cliente (Windows)
Duplo clique em `cliente-remoto/VPN-PoC.cmd`, aceitar o pedido de administrador e escolher no menu:
1. **Preparar:** instala o WireGuard e gera `VPN-PoC-relatorio.txt` na Área de Trabalho (Windows, redes, colisões,
   chave **pública**). Mandar esse arquivo; ele não tem segredo.
2. **Conectar:** pede o Endpoint e a chave pública do servidor, liga o túnel e cria os atalhos de RDP e de arquivos.
3. **Testar:** portas 445/3389, handshake e latência → `VPN-PoC-teste.txt`.
4. **Remover:** apaga o túnel, a chave e os atalhos (e, se quiser, o WireGuard).

Usado pelo cliente remoto em 11/12/2026 (Windows 11 Pro): o relatório chegou sem colisão de rede e o túnel fechou (T5).

## Regras que valem em qualquer versão
- No trabalho, o firewall/VPN fica num **aparelho só dele**, nunca numa VM dentro do Windows Server ([detalhes](docs/borda-do-trabalho.md)). Na PoC ele é uma VM só porque é teste.
- 3389 e 445 **nunca** abertos para a internet; só a UDP 51820 do WireGuard, com fechamento obrigatório no fim (na PoC: sem prazo até a Fase 10, D11).
- Chave privada gerada na máquina do usuário; para o servidor vai só a pública.
- Cada usuário da VPN só alcança o que a regra dele libera; o resto é bloqueado e fica no log.

## Versões
[SemVer](https://semver.org/lang/pt-BR/), com tag `vX.Y.Z` e release no GitHub a cada mudança; histórico em
[`CHANGELOG.md`](CHANGELOG.md).

| Versão | Quando sobe |
|---|---|
| **0.x** | Planejamento e execução, até terminarem os testes (até 12/12/2026) |
| **1.0.0** | PoC executada, com os resultados dos testes no repositório (**12/12/2026**) |
| **MAJOR** (depois do 1.0) | Muda o desenho (outra topologia, outra faixa de IP) ou o script exige que os clientes já configurados refaçam tudo |
| **MINOR** | Plano, fase, teste ou decisão nova; função nova no script; resultado de teste registrado |
| **PATCH** | Correção, texto, ajuste no script sem mudar o uso |

Para saber qual versão do script um cliente está usando, compare com a release correspondente.
