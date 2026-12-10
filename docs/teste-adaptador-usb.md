# Teste do adaptador USB → Ethernet (10/12/2026)

Adaptador que vai ser a porta física da **rede interna** na versão B (`vmbr1`). Testado no host Proxmox (iMac 2017,
`iMac18,1`) antes de entrar no plano. Classificação: [V] verificado, [I] inferido, [?] desconhecido.

## O adaptador
| Item | Valor |
|---|---|
| Aparelho | Hub USB-C com leitor de cartão e porta Ethernet (dentro: hub USB 2.0 + chip de rede) [V `lsusb -t`] |
| Chip de rede | WCH **CH397** (`1a86:e397`, "USB 10/100 LAN") [V] |
| Velocidade | **10/100**. Não existe modo gigabit: o limite é do chip. O hub também é USB 2.0 (480 Mb/s) [V] |
| Driver no Linux | `cdc_ether`, que já vem no kernel (nada a instalar). Nome da interface: `enx` + MAC [V] |
| Modos USB do chip | 3 configurações: 1 = do fabricante, **2 = ECM (a que o Linux usa)**, 3 = NCM [V `lsusb -v`] |

## Resultados
| Teste | Resultado |
|---|---|
| Primeira conexão | ⚠️ Link a 100 Mb/s e **envio** ok, mas **0 pacotes recebidos** (a placa principal, no mesmo switch, via 74 broadcasts em 15 s) [V] |
| Modo NCM (config 3) | ❌ Sem link e se desconecta sozinho em ~10 s. **Não usar** [V] |
| Depois de um reset USB | ✅ Passou a receber: 100/100 quadros unicast e 100/100 broadcast [V] |
| DHCP (num namespace isolado, sem mexer no host) | ✅ Pegou IP do roteador de casa (devolvido depois) [V] |
| Ping no gateway, 200 pacotes | ✅ 0% de perda, ~0,9 ms [V] |
| Quadros de 1500 bytes sem fragmentar | ✅ 0% de perda [V] |
| Sites (google.com, g1.globo.com) | ✅ ~0,17 s [V] |
| Download da internet (3 medições) | ✅ 91–92 Mb/s (o teto real de um link de 100) [V] |
| Envio na rede local | ✅ 93 Mb/s [V] |
| 90 s de ping com download junto | ✅ 0 perdidos de 450, nenhum erro [V] |
| 3 reconexões simuladas (`authorized` 0 → 1) | ✅ Voltou a receber nas 3 [V] |
| Boot a frio com ele conectado | ✅ Recebeu 74 pacotes em 10 s [V] |
| **Desplugar fisicamente com o host ligado** | ❌ **O host reiniciou na hora** (ver abaixo) [V] |

## O reinício ao desplugar
- O log do host para de repente, sem sequência de desligamento. Não ficou registro de pânico (pstore vazio) [V].
- Neste host, **nenhum software consegue reiniciar a máquina sozinho**. Um kernel panic congela em vez de reiniciar
  (`kernel.panic=0`), e o watchdog está desligado [V].
- Os contadores dos discos de "ligou" e de "desligamento inseguro" subiram 1 cada. Ou seja, a energia foi cortada de
  verdade, como num reset de hardware [V].
- O mesmo host já tinha reiniciado ao desconectar outras coisas do USB, antes deste adaptador [D usuário].
- Causa: **elétrica, no host** (porta, fonte, aterramento ou o controle de energia da placa-mãe), não no driver nem no
  adaptador [I]. A investigação detalhada fica no registro do homelab, fora deste repositório.

## Conclusão para a PoC
O adaptador **serve** para a versão B: 100 Mb/s chegam para DHCP, navegação, RDP e cópia de arquivos pela VPN. O
gargalo do cliente remoto é a internet dele, não a placa. Ele exige dois cuidados, que estão na Fase 3 do plano B:

1. **Nunca plugar nem desplugar nada do USB do host com ele ligado.** O adaptador fica conectado o tempo todo; para
   tirar, só com o host desligado num horário combinado.
2. **Conferir que ele recebe antes de cada sessão de testes.** Se a contagem de pacotes recebidos não sobe em 10 s,
   reiniciar o USB dele pelo sistema (sem desplugar):
   ```sh
   I=enx…            # nome da interface
   D=$(readlink -f /sys/class/net/$I/device/..)   # o aparelho USB
   a=$(cat /sys/class/net/$I/statistics/rx_packets); sleep 10
   [ "$(cat /sys/class/net/$I/statistics/rx_packets)" -gt "$a" ] && echo "recebe: ok" || {
     echo 0 > $D/authorized; sleep 2; echo 1 > $D/authorized; echo "USB reiniciado: conferir de novo"; }
   ```
   Depois de reiniciar o USB, o Proxmox precisa recolocar a interface na `vmbr1` (`ifreload -a`).
