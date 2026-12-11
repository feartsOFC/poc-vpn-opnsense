# Borda do trabalho: firewall/VPN num aparelho próprio

Recomendação para levar ao desenho final, depois da PoC. Complementa o briefing ([`contexto-trabalho.md`](contexto-trabalho.md)),
que já pede "VPN fora do Windows Server 2016" e indica o desenho **1b** (OPNsense como firewall/roteador) como o mais
seguro.

## A regra: o firewall de borda é um aparelho exclusivo
O OPNsense (firewall, roteador e VPN) roda **num equipamento só dele**. **Não** roda numa VM dentro do Windows
Server, nem dentro de qualquer máquina que também faça outro serviço.

| | Aparelho próprio (recomendado) | VM dentro do Windows Server (não usar) |
|---|---|---|
| Se o Windows Server reiniciar (atualização, travamento, falha de disco) | Internet e VPN continuam no ar | **Todo mundo fica sem internet e sem VPN** até o servidor e a VM voltarem |
| Se o servidor for invadido | O firewall continua separado e segue bloqueando | O invasor já está na máquina que **é** o firewall: pode desligar as regras |
| Atualizações | Firewall e servidor atualizam em horários independentes | Cada reinício do Windows derruba a rede da empresa |
| Migração do Server 2016 (fim do suporte em jan/2027) | O firewall não muda | A rede inteira vai junto na migração |
| Exposição da placa de rede | A WAN (internet) só chega no firewall | O Windows enxerga a placa da internet; um erro de configuração expõe o servidor |
| Diagnóstico | "Rede caiu" e "servidor caiu" são problemas separados | Os dois se misturam |

**Por que a PoC usa VM:** no homelab, o OPNsense roda numa VM do Proxmox só porque é **teste**, num hipervisor que
não é o servidor Windows. Os resultados de regras, VPN e desempenho valem para o aparelho próprio. Já a
disponibilidade (o que acontece quando o host reinicia) **não** representa a produção, e a PoC mostrou isso: no host
de teste, um reinício derruba tudo.

## O aparelho
- **Mini PC com 2 ou mais portas de rede**, com o OPNsense instalado direto no disco (sem Windows e sem hipervisor).
  Para a VPN de poucos usuários, um processador modesto, 4–8 GB de RAM e SSD pequeno sobram.
- **Placas de rede Intel** (i210/i225/i226/i350 para gigabit; X520/X710 para 10G SFP+). O OPNsense roda sobre
  FreeBSD, e Intel é a família com melhor suporte. Evitar Realtek.
- **Nobreak** para o firewall e o modem/ONT da operadora. Sem internet, não há VPN.
- **Tomada com terra** (NBR 5410). A PoC mostrou que, sem terra, tirar um cabo do equipamento pode reiniciar a máquina.
- **Plano B:** guardar a configuração exportada do OPNsense (**sem** as chaves privadas no mesmo lugar) e manter o
  roteador antigo configurado, pronto para ligar no lugar.
- Se a empresa preferir virtualizar a borda mesmo assim, que seja num **hipervisor dedicado só a isso** (ex.:
  Proxmox num mini PC), com a placa da WAN **passada inteira para a VM** (PCI passthrough, VT-d/IOMMU ligado). Nunca
  dentro do Windows Server.

## Entrada da internet: cabo ou fibra (SFP)
O aparelho pode receber a internet por cabo de rede (RJ45) ou direto pela fibra, numa porta **SFP**. O desenho fica:
uma porta para a **WAN** (internet) e outra para a **LAN** (rede da empresa), separadas no cabo.

| Como a internet chega | O que usar na WAN |
|---|---|
| Modem ou ONT da operadora com saída em cabo de rede | Porta RJ45 comum (o modem em modo bridge, se possível) |
| **Link dedicado de fibra** (ponto a ponto, comum em empresa) | **Módulo SFP** do tipo que a operadora indicar (ex.: 1000BASE-LX), direto na placa |
| **Fibra GPON** (a mais comum em plano residencial ou PME) | Manter a ONT da operadora e entrar por cabo. Um SFP "ONT no módulo" só funciona se a operadora aceitar e cadastrar o número de série, e muitas não permitem |

Cuidados com SFP:
- Placas Intel com SFP às vezes **recusam módulos de outras marcas**. Comprar o módulo compatível com a placa ou
  confirmar antes se o driver aceita.
- Placa com **1 SFP + 1 RJ45** na mesma peça existe, mas é menos comum. **2 portas SFP** (uma com módulo SFP-RJ45) ou
  **SFP + a porta de rede da placa-mãe** dão o mesmo resultado.
### No trabalho (respondido em 10/12/2026): GPON + IP fixo [D]
- **A WAN do aparelho é uma porta RJ45 comum**, ligada por cabo à ONT da operadora. **Não precisa de placa nem de
  módulo SFP**: a fibra termina na ONT, que continua sendo da operadora.
- **IP fixo = sem DNS dinâmico.** O cliente da VPN aponta direto para o IP fixo (ou para um nome no domínio da empresa
  que aponte para ele). O problema de "o IP mudou e o túnel caiu", que existe na PoC em casa, não existe no trabalho.
- **Pedir à operadora a ONT em modo bridge**, com o IP fixo entregue ao firewall. Assim o OPNsense recebe o IP público
  direto, sem NAT duplo, e é ele quem abre a porta UDP do WireGuard. Perguntar **como o IP fixo é entregue**: PPPoE
  com usuário e senha (comum em plano empresarial no Brasil; o OPNsense faz PPPoE na WAN), IP estático ou DHCP.
- **Se a operadora não fizer bridge:** a ONT continua roteando e encaminha só a UDP 51820 para o OPNsense (fica parecido
  com o desenho 1a, com NAT duplo). Funciona, mas a regra de borda passa a depender da ONT, e a configuração dela
  costuma ser controlada pela operadora.
- Perguntar também: o IP fixo é um só ou um bloco (/29 etc.)? Há outro serviço usando esse IP hoje (port forward
  existente na ONT)?

## O que levar para o responsável de rede
1. Firewall/VPN num **aparelho exclusivo**, fora do Windows Server (regra do briefing + tabela acima).
2. A internet chega por **GPON e a empresa tem IP fixo** (10/12). WAN em RJ45 a partir da ONT, sem SFP e sem DNS
   dinâmico. Falta confirmar com a operadora: ONT em bridge e como o IP fixo é entregue (PPPoE, estático ou DHCP).
3. Nobreak e tomada aterrada para o firewall e o equipamento da operadora.
4. Plano B com o roteador atual guardado e configurado.
