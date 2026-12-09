# Contexto: VPN para acesso remoto aos serviços do servidor Windows

> Briefing do trabalho que originou a PoC (09/12/2026). Resume decisões e análises já feitas em conversa.
> Itens marcados como **[EM ABERTO]** ainda não foram decididos.

## Objetivo

Permitir que usuários acessem remotamente os serviços hospedados num servidor Windows, via VPN, com foco em:

1. **Praticidade** (implantação e manutenção)
2. **Eficiência** (latência / desempenho)
3. **Segurança**

## Ambiente atual

| Item | Valor |
|---|---|
| Servidor | Windows Server 2016 Datacenter |
| CPU | Intel Core i5-7400 |
| RAM | 8 GB |
| Função | Hospeda os serviços/dados que precisam ser acessados remotamente |

**[EM ABERTO]**
- Quais serviços serão acessados: arquivos (SMB), RDP, sistema web, outros?
- A conexão de internet tem **IP público** ou está atrás de **CGNAT**?
- Quantos usuários remotos e quais dispositivos (Windows, celular etc.)?

## Restrição crítica: fim de suporte do Windows Server 2016

- O suporte estendido do Windows Server 2016 termina em **janeiro de 2027**. Depois disso, ele não recebe mais atualizações de segurança.
- Consequência: **o servidor não deve ser a porta de entrada da rede.** Evitar RRAS (VPN nativa do Windows) com portas abertas direto para ele. Se a VPN for comprometida, o atacante chega direto na máquina que guarda os dados.
- Planejar migração (OS mais novo) ou isolamento forte desse servidor.

## Opções avaliadas

### 1. VPN na borda (equipamento separado) — mais segura

Um equipamento dedicado termina a VPN antes de o tráfego chegar ao servidor.

Há duas formas de implantar:

- **1a. Caixa de VPN dentro da LAN (mais simples).** O roteador atual continua sendo o roteador. Basta um redirecionamento de porta (ex.: UDP 51820 para WireGuard) apontando para a caixa.
- **1b. Caixa vira firewall/roteador (mais segura).** OPNsense ou pfSense no equipamento, modem da operadora em bridge. Permite regras granulares ("usuário VPN só acessa porta X do servidor Y") e segmentação de rede (VLANs).

**Resposta à dúvida "a VPN na borda precisa gerenciar o roteador?":** não necessariamente. No modelo 1a, o roteador segue igual e só precisa de um port forward. Gerenciar o roteador (1b) é opcional, mas é o que dá mais controle e segurança.

Hardware sugerido para a borda: mini PC com Intel N100 (ou similar) e 2+ portas de rede Intel (i226). Sobra desempenho para WireGuard + firewall.

### 2. VPN dentro do próprio servidor (i5) — menos segura

- Prática no início, mas expõe diretamente o Server 2016, que está prestes a ficar sem patches.
- **Não recomendada.**

### 3. Rede overlay (Tailscale / Headscale / NetBird) — mais prática

- Usa WireGuard por baixo, com conexão P2P direta na maioria dos casos, então a latência é equivalente.
- **Não precisa abrir porta** e funciona mesmo atrás de CGNAT.
- Rodar como **subnet router** numa máquina Linux pequena da rede (não no Server 2016).
- Controle de acesso por ACLs.
- Headscale ou NetBird permitem ficar 100% self-hosted, sem depender do serviço de coordenação da Tailscale.

## Comparativo

| | Borda (separado) | Dentro do i5 | Overlay |
|---|---|---|---|
| Segurança | ★★★ (melhor) | ★ (pior) | ★★ |
| Latência | Igual (WireGuard) | Igual (WireGuard) | Igual (P2P) |
| Praticidade | Média | Alta no início | Altíssima |

## Notas de desempenho / latência

- A latência é dominada pelo caminho na internet e pelo protocolo, não pelo local onde a VPN roda.
- **Usar WireGuard.** Evitar OpenVPN sobre TCP e SSTP (mais lentos).
- Até o i5-7400 faria WireGuard perto de 1 Gbps; CPU não é gargalo em nenhum cenário.

## Recomendação

- **Mais seguro:** OPNsense na borda (opção 1b) + WireGuard + regras liberando só os serviços necessários, nunca a rede inteira.
- **Mais prático:** Tailscale/Headscale/NetBird como subnet router numa máquina Linux separada do Server 2016.

## Regras obrigatórias (qualquer opção)

- **Nunca** expor RDP (3389) ou SMB (445) diretamente na internet.
- Acesso remoto só via VPN, com permissões mínimas por usuário/serviço.
- VPN fora do Windows Server 2016.
- Planejar migração ou isolamento do Server 2016 por causa do fim de suporte.

## Próximos passos sugeridos

1. Responder os itens **[EM ABERTO]** (serviços, IP público vs. CGNAT, usuários).
2. Escolher entre borda (1a/1b) e overlay.
3. Definir hardware da borda, se for o caso.
4. Desenhar regras de acesso (quem acessa o quê).
5. Implantar, testar a partir de fora da rede e documentar.
