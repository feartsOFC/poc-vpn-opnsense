# Changelog

Formato: [SemVer](https://semver.org/lang/pt-BR/). Mais nova em cima.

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
