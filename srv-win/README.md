# SRV-WIN sem tela (instalação automática)

O "Windows Server do trabalho" da PoC: Windows Server 2025 Standard **Evaluation** (Core, 180 dias), instalado sem
ninguém na frente da tela numa VM do Proxmox (ver a D4 revista em [`docs/execucao-versao-b.md`](../docs/execucao-versao-b.md)).

| Arquivo | O que faz |
|---|---|
| `autounattend.template.xml` | Respostas da instalação: disco MBR (SeaBIOS), imagem 1 (Standard Core), nome `SRV-WIN`, IP fixo 172.20.77.10/24, gateway e DNS 172.20.77.1, fuso de Brasília, teclado ABNT2, senha do Administrator e um logon automático só para rodar o `setup.ps1` |
| `setup.ps1` | Roda uma vez no primeiro logon: usuário `vpnteste` (Remote Desktop Users), pasta `C:\Arquivos` compartilhada como `Arquivos` (vpnteste altera, Administrators controle total), `teste-512MB.bin` aleatório + `LEIA-ME.txt`, RDP ligado, firewall de RDP/arquivos/ping **só** de 172.20.77.0/24 e do túnel 10.99.77.0/24, e depois desliga o logon automático e apaga as cópias do arquivo de respostas |

## Como usar
1. Trocar `@@MAC@@` pelo MAC da placa da VM (formato `AA-BB-CC-DD-EE-FF`) e `@@ADMIN_PASS@@` pela senha do Administrator.
   O arquivo preenchido se chama `autounattend.xml` e **nunca** vai para o git.
2. Montar uma 2ª ISO com `autounattend.xml`, `setup.ps1` e um `vpnteste.txt` com a senha do usuário de teste
   (ex.: `genisoimage -J -r -V UNATTEND -o unattend.iso pasta/`).
3. VM: SeaBIOS, disco SATA, placa e1000 (o Windows já tem o driver), as duas ISOs como CD-ROM, boot pelo disco e
   depois pela ISO do Windows. Ligar e esperar (~45 min num HD comum). Fim: `C:\setup-srvwin.ok` e o log em
   `C:\setup-srvwin.log`.
4. Apagar a ISO de respostas e os arquivos com senha logo depois e ejetar os dois CD-ROMs.
