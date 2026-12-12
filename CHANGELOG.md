# Changelog

Formato: [SemVer](https://semver.org/lang/pt-BR/). Mais nova em cima.

## [1.0.1] — 12/12/2026

### Mudou
- Fase 10: redirecionamento da UDP 51820 desativado no roteador de casa (porta da VPN fechada).

## [1.0.0] — 12/12/2026

**PoC executada.** A versão B foi montada e testada; os resultados estão no repositório.

### Novo
- README: estado "PoC executada" e a seção **Resultados** (o que se queria provar × o que deu: acesso de escritório,
  VPN a ~11 MB/s e 44 ms, RDP fluido, só o liberado alcançável, nada exposto além da VPN, isolamento da rede de casa,
  corte de usuário na hora) com os documentos para levar ao trabalho.

### Mudou
- Fase 10: PC Bruno de volta à rede de casa; registrado o que ficou ligado (redirecionamento da 51820, adaptador).
- Tabela de versões: 0.x vai até 12/12/2026; 1.0.0 = esta.

## [0.16.0] — 12/12/2026

### Novo
- `docs/config-opnsense.md` + `opnsense/config-final-poc-b.sanitizada.xml`: configuração final do OPNsense exportada
  e explicada (sem chaves, senhas, certificado, nomes reais nem MACs), com o que mudar ao levar para o trabalho.
- Fase 10 começou: VMs do OPNsense e do SRV-WIN paradas, sem iniciar no boot, com backup avulso protegido fora do
  backup diário e do rodízio. Pegadinha: Windows Server não desliga pelo botão (ACPI) com ninguém logado.

## [0.15.0] — 12/12/2026

### Mudou
- T11 e T12 retirados da Fase 9 por decisão do responsável. Fase 9 concluída (T1 e T3–T10 ok; T2 não se aplica).

## [0.14.0] — 12/12/2026

### Novo
- T10 passou: desligar o peer corta o cliente remoto na hora; religado, o túnel volta em segundos.
- Pegadinhas: desligar o peer também o tira da instância (religar exige marcá-lo de novo); ao revogar, derrubar as
  conexões abertas do IP de túnel.

## [0.13.1] — 12/12/2026

### Corrigido
- Plano B atualizado com o que foi executado, marcado **[revisto]**: o SRV-WIN é a VM213 **no Proxmox**, na ponte da
  rede interna (não dentro do PC Bruno, nem no Hyper-V, nem no VirtualBox). Desenho, D4, Fase 6, T2 e Fase 10 corrigidos;
  D1, D2, D5, D6, D8 e D11 marcadas como decididas; PCs com o cabo na rede interna e o Wi-Fi na rede de casa.
- Registro da execução: D5 decidida, dúvida da reserva do PC Lucas resolvida, regra 5 da WAN com a porta já
  encaminhada, legenda "PoC B 1/2/3" das regras no log, T11 e T12 listados como pendentes, ordem dos testes.
- README: script do cliente já usado (11/12), prazo da porta conforme a D11, versão 0.x = planejamento e execução.
- Plano A marcado como não executado.

## [0.13.0] — 12/12/2026

### Novo
- T7 passou: RDP pela VPN só em TCP, com o cliente remoto satisfeito com a fluidez. Da Fase 9 falta só o T10.

## [0.12.1] — 12/12/2026

### Mudou
- T8: `https://10.0.77.43` também falha para o cliente remoto (nem entra no túnel, pela rota do próprio cliente).
- T7: decisão de não liberar UDP 3389 na PoC registrada.

## [0.12.0] — 12/12/2026

### Novo
- T1 validado na tela; T6 com o hash da cópia conferido; T8 passou (painel e PC bloqueados para o túnel, no log).
- T7 parcial: o RDP passa em TCP, mas o cliente também tenta UDP 3389, que a regra não libera. Pegadinha registrada
  (liberar TCP e UDP 3389 no trabalho), junto com restringir o painel do OPNsense aos administradores.

## [0.11.0] — 12/12/2026

### Novo
- T9 passou: 50 pings pela VPN sem perda, 31/44/181 ms (mín/méd/máx); na rede interna, < 1 ms.

## [0.10.0] — 12/12/2026

### Novo
- T6 passou: o cliente remoto copiou o arquivo de 512 MB pela VPN a ~11 MB/s (≈ 90 Mb/s), quase igual à cópia
  dentro da rede interna; a estimativa de ~47 Mb/s do plano ficou abaixo do real.

## [0.9.0] — 12/12/2026

### Novo
- Fase 9 começou: T1 (cópia na rede interna a 10,9 MB/s, teto do adaptador USB), T3 (rede de casa não entra nem
  forçando a rota) e T4 (3389/445 fechadas de fora, com sondas externas e controle) passaram; T8 parcial (painel do
  OPNsense bloqueado para o túnel). SHA-256 do arquivo de teste registrado para o T6.

## [0.8.1] — 12/12/2026

### Novo
- `docs/nat-rede-interna.md`: a configuração de NAT da rede interna lida do OPNsense (saída automática, sem
  redirecionamento nem NAT 1:1), conferida nas conexões ativas; por que o túnel não tem NAT; os caminhos com NAT duplo
  em casa e o NAT único do trabalho.

## [0.8.0] — 12/12/2026

### Novo
- Fases 3 a 6 feitas: switch próprio da rede interna no adaptador USB do Proxmox; PC Bruno (.20) e PC Lucas (.23)
  na rede interna pelo cabo, com o teste de internet ok; os dois abrem o SRV-WIN (SMB e RDP) sem VPN.
- `srv-win/`: instalação sem tela do Windows Server 2025 de avaliação (arquivo de respostas com campos a preencher +
  `setup.ps1` que cria usuário, pasta compartilhada, arquivo de teste de 512 MB e o firewall só para a rede interna e
  o túnel).

### Mudou
- D4: o SRV-WIN é uma VM no Proxmox, e não dentro do PC Bruno. D5: Windows Server 2025 (Core, inglês).
- Os PCs ficam com o Wi-Fi na rede de casa (saída de emergência e acesso ao Proxmox); o NAT 1:1 fica em aberto.
- README: estado, desenho e a pasta nova.

## [0.7.0] — 11/12/2026

### Novo
- **T5 passou:** o túnel do cliente remoto fecha com o OPNsense (handshake e keepalive conferidos).

### Corrigido
- Fase 8: a abertura por NAT-PMP não funcionava (o roteador aceitava e não encaminhava; provado com sondas externas).
  Trocada por redirecionamento fixo no roteador. Pegadinha registrada.

## [0.6.0] — 11/12/2026

### Novo
- Fase 7: peer `remoto1` cadastrado com a chave do relatório do cliente remoto (sem colisão de rede).
- Fase 8: UDP 51820 aberta no roteador de casa por NAT-PMP, sem prazo (decisão registrada como D11); senha root
  trocada antes de abrir. Limite do NAT-PMP (some se o roteador reiniciar) anotado.

## [0.5.0] — 10/12/2026

### Novo
- `docs/execucao-versao-b.md`: registro da execução. Fase 1 (snapshot, inicialização automática) e Fase 2 (rede
  interna 172.20.77.1/24, DHCP com reservas, Unbound com só `.home` encaminhado) feitas; lado do OPNsense da Fase 7
  pronto (instância `wg-poc`, interface WG_POC, aliases e regras por usuário). Decisões D2 e D8 tomadas; pegadinhas
  encontradas na configuração.

### Mudou
- README: estado "em execução" e link para o registro.
- Plano B, Fase 2: aviso de que a opção 2 do console apaga a faixa de DHCP do dnsmasq.

## [0.4.1] — 10/12/2026

### Mudou
- Teste do adaptador, planos A e B, README e borda do trabalho: tirados os detalhes que eram só do equipamento do
  homelab (ficam no registro do homelab). Os resultados de rede do adaptador e a checagem de recepção continuam.

## [0.4.0] — 10/12/2026

### Novo
- `docs/borda-do-trabalho.md`: decisão sobre a entrada da internet no trabalho, que chega por **GPON** e tem **IP fixo**.
  A WAN do aparelho é RJ45 a partir da ONT (sem SFP), e sem DNS dinâmico. Pedir à operadora a ONT em bridge e saber
  como o IP fixo é entregue (PPPoE, estático ou DHCP); se não houver bridge, port forward da UDP 51820 na ONT.

## [0.3.0] — 10/12/2026

### Novo
- `docs/borda-do-trabalho.md`: recomendação para o desenho final. O firewall/VPN fica num **aparelho exclusivo** (mini
  PC com OPNsense), **nunca numa VM dentro do Windows Server**, com uma tabela de motivos (disponibilidade, invasão,
  atualizações, migração do Server 2016, exposição da WAN). Também traz a escolha do aparelho e das placas (Intel),
  nobreak, plano B e a entrada da internet por cabo ou fibra **SFP** (link dedicado × GPON, módulos
  compatíveis).

### Mudou
- README e plano B: a regra do aparelho exclusivo, com link para o documento novo.

## [0.2.0] — 10/12/2026

### Novo
- Resultado do teste do adaptador USB → Ethernet da versão B (`docs/teste-adaptador-usb.md`): chip CH397, 10/100,
  funciona a 91–93 Mb/s sem perda; na primeira conexão chegou a não receber nada até um reset do USB; o modo NCM é
  instável.

### Mudou
- Versão B: material físico e D1 com o adaptador testado; Fase 3 com a checagem de recepção (1a), repetida no início
  de cada sessão; riscos e seção 6.3 com o adaptador sem receber.
- Versão A: Fase 8 com a mesma checagem.
- README: estado atualizado e link para o teste.

### Corrigido
- README: "cliente remoto" repetido na tabela de conteúdo.

## [0.1.1] — 09/12/2026

### Mudou
- README: política de versões do repositório (0.x = planejamento, 1.0.0 = PoC executada com resultados; o que conta
  como MAJOR, MINOR e PATCH).

## [0.1.0] — 09/12/2026

### Novo
- Briefing do trabalho (`docs/contexto-trabalho.md`): opções de borda 1a/1b, VPN no servidor e overlay; regras
  obrigatórias.
- Plano da **versão A** (rede única, modelo 1a): WireGuard no OPNsense, NAT do túnel para a LAN, regras por usuário,
  testes de fora pelo 4G e comparação com o Tailscale. Fase opcional de gateway dos PCs e de adaptador USB.
- Plano da **versão B** (duas redes, modelo 1b): rede interna 172.20.77.0/24 atrás do OPNsense, com PC Bruno e PC
  Lucas como clientes sem VPN, a VM SRV-WIN como servidor e o cliente remoto (outro estado) como cliente remoto. Inclui a regra de
  ouro "a rede interna nunca fica sem internet", o 1:1 NAT para backup/Wake/minerva, o plano B físico e os testes T1–T12.
- Script do cliente Windows (`cliente-remoto/`): Preparar, Conectar, Testar e Remover, com menu pelo `VPN-PoC.cmd`.
