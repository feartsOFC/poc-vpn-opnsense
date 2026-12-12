# PoC VPN — OPNsense + WireGuard

Prova de conceito, montada num homelab Proxmox, da VPN de acesso remoto ao servidor Windows do trabalho. Ela compara
os desenhos de borda **1a** (caixa de VPN dentro da LAN) e **1b** (OPNsense como firewall/roteador de uma rede
separada) e testa as regras por usuário.

> Nomes de pessoas e MACs são **exemplos** (PC Bruno, PC Lucas, cliente remoto); os IPs são os da rede de teste.
>
> **Estado: em execução (versão B).** Fases 1 a 8 feitas em 10–12/12/2026: o túnel do cliente remoto fecha (T5 ok), a rede
> interna está no ar com um switch próprio e os dois PCs abrem o SRV-WIN (VM no Proxmox) sem VPN. **Fase 9 (testes) concluída:** T1 e T3–T10 ok (~11 MB/s e 44 ms pela VPN, RDP fluido, revogação na hora). Fase 10 (encerramento) em andamento: configuração exportada; VMs paradas com backup. Andamento em [`docs/execucao-versao-b.md`](docs/execucao-versao-b.md). As decisões em aberto estão na seção 5 de cada plano.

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
| **0.x** | Planejamento e execução, até terminarem os testes (agora) |
| **1.0.0** | PoC executada, com os resultados dos testes no repositório |
| **MAJOR** (depois do 1.0) | Muda o desenho (outra topologia, outra faixa de IP) ou o script exige que os clientes já configurados refaçam tudo |
| **MINOR** | Plano, fase, teste ou decisão nova; função nova no script; resultado de teste registrado |
| **PATCH** | Correção, texto, ajuste no script sem mudar o uso |

Para saber qual versão do script um cliente está usando, compare com a release correspondente.
