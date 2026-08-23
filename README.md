# Projeto Portfólio: Administração de Infraestrutura Linux (CentOS 9) via Windows + macOS

> Laboratório multiplataforma: Windows (host/hypervisor) + macOS (cliente de testes) administrando duas VMs CentOS Stream 9 com DNS, Apache (virtual hosts), MariaDB (replicação master-slave) e hardening básico de acesso remoto (SSH).

Baseado no exame final de Sistemas Operacionais, adaptado para demonstrar competências de **SysAdmin / Infraestrutura / SysOps** em três sistemas: Windows, macOS e Linux.

---

## 1. Por que essa arquitetura

| Máquina | Papel | O que demonstra |
|---|---|---|
| **Windows** | Host/hypervisor das 2 VMs (Hyper-V ou VirtualBox) + WSL2 para scripts auxiliares | Administração de virtualização em Windows, PowerShell, WSL2, redes virtuais |
| **macOS** | "Equipo de prueba" — cliente que testa SSH, DNS, HTTP, MySQL | Uso de terminal Unix nativo, ferramentas de diagnóstico de rede |
| **VM#1 `ares`** | CentOS Stream 9 minimal | DNS primário, Apache (2 vhosts), MariaDB master |
| **VM#2 `zeus`** | CentOS Stream 9 minimal | DNS secundário (zona escrava), MariaDB slave (replicação) |

Recrutadores de infraestrutura valorizam ver você transitando entre os três terminais — é isso que separa "sei usar Linux" de "sei administrar um ambiente heterogêneo real".

---

## 2. Setup do ambiente

### 2.1 No Windows (host)
1. Ative a virtualização: **Hyper-V** (Windows Pro/Enterprise) ou instale **VirtualBox** (funciona em qualquer edição — recomendo VirtualBox por portabilidade e por ser mais fácil de mostrar no vídeo).
2. Baixe o ISO do **CentOS Stream 9 (minimal)**.
3. Crie uma **rede interna isolada** (Host-only Adapter no VirtualBox, ou "Rede Interna" no Hyper-V) — assim as VMs não ficam expostas à internet nem ao seu Wi-Fi real.
4. Crie as duas VMs (`ares` e `zeus`), 1-2 GB RAM, 15-20 GB disco cada, instalação minimal.
5. Instale o **WSL2** (`wsl --install`) — vai te servir para rodar scripts bash de automação/checagem a partir do próprio Windows, e é um ponto extra a mostrar no vídeo/README ("gerencio via PowerShell e via WSL2").

### 2.2 No macOS (cliente de teste)
- Terminal nativo já tem `ssh`, `dig`/`nslookup`, `curl`, `ping`, `mysql` (ou instale via `brew install mysql-client`).
- Esse é o "equipo de prueba" da consigna original: você usa o Mac só para **testar/validar** o que configurou no Windows+VMs, não para hospedar nada.

### 2.3 Conectividade
- Configure IP estático nas VMs (ex: `192.168.56.10` para `ares`, `192.168.56.11` para `zeus`) na rede interna do hypervisor.
- Habilite o compartilhamento dessa rede interna com o Mac (se estiverem em rede física separadas, use uma VPN leve tipo **Tailscale** entre Windows e Mac para simular "acesso remoto real" sem expor nada à internet pública — ótimo argumento de segurança para o vídeo).

---

## 3. Passo a passo (mapeado na consigna original)

### VM#1 — `ares.miempresa.com.ar`

**Rede**
```bash
nmcli con mod "System eth0" ipv4.addresses 192.168.56.10/24
nmcli con mod "System eth0" ipv4.gateway 192.168.56.1
nmcli con mod "System eth0" ipv4.dns "192.168.56.1"
nmcli con mod "System eth0" ipv4.method manual
nmcli con up "System eth0"

dnf remove -y firewalld
setenforce 0
sed -i 's/^SELINUX=.*/SELINUX=disabled/' /etc/selinux/config
```

**Usuários e SSH** — ⚠️ ver seção 4 (sanitização de senhas antes de gravar/publicar)
```bash
useradd admin && passwd admin
usermod -aG wheel admin      # sudo total

useradd jlopez && passwd jlopez

# /etc/ssh/sshd_config
AllowUsers root admin
systemctl restart sshd
```

**Ferramentas**
```bash
dnf install -y epel-release
dnf install -y webmin mc
```

**DNS (BIND)** — zona `miempresa.com.ar` com os registros pedidos (NS, MX, A para `dns1`, `dns2`, `ares`, `zeus`, `www`, `interno`, `mail`, `mysql`).

**Apache** — dois VirtualHosts (`miempresa.com.ar` e `interno.miempresa.com.ar`), com `ErrorDocument 404 /error.html` e `DirectoryIndex` diferente em cada um (`index.html` vs `index.php`), conforme a tabela da consigna.

**MariaDB** — usuários `miempresa`, `kiosko_consulta` (somente `SELECT`), `int_miempresa`, e replicação configurada como master.

### VM#2 — `zeus.miempresa.com.ar`
- Mesma base de rede/SSH/hardening.
- DNS como **zona escrava** de `miempresa.com.ar`.
- MariaDB configurado como **slave** replicando a base `miempresa` de `ares`.

> O passo a passo completo de cada comando (BIND, Apache vhosts, replicação MySQL) eu posso detalhar em arquivos separados dentro do repo (`docs/01-rede.md`, `docs/02-ssh.md`, `docs/03-dns.md`, `docs/04-apache.md`, `docs/05-mysql.md`) se quiser — assim o README fica limpo e cada tópico vira um "capítulo" que também pode virar um post individual no LinkedIn.

---

## 4. IMPORTANTE — Sanitização antes de gravar/publicar

Sua preocupação está certíssima. Antes de gravar o vídeo ou subir qualquer coisa ao GitHub:

**Nunca exponha:**
- Senhas reais (a consigna usa `1234`/`dificil` propositalmente fracas — **troque por senhas fortes na sua versão real**, e no vídeo/repo use placeholders tipo `<SUA_SENHA_AQUI>` ou variáveis de ambiente).
- IPs públicos reais, chaves SSH privadas, arquivos `id_rsa`, `authorized_keys`, `/etc/shadow`.
- Tokens do Webmin, hashes de banco, dumps de `.my.cnf`.
- Qualquer print/trecho de tela que mostre seu IP público real ou nome de rede Wi-Fi.

**Como fazer isso na prática:**
1. **Repositório:** suba só os **scripts/templates** (arquivos `.conf`, `.sh`), nunca dados reais gerados. Use variáveis (`$DB_PASS`, `${ADMIN_PASS}`) lidas de um `.env` que fica no `.gitignore`.
2. Adicione `.gitignore` cobrindo: `*.log`, `.env`, `*.pem`, `id_rsa*`, `*.sql` (dumps reais).
3. **Vídeo:** grave em uma rede isolada (host-only, sem NAT para internet) — assim mesmo que apareça um IP na tela, é um IP privado (`192.168.x.x`) sem valor para um atacante.
4. Ao digitar senhas no terminal durante a gravação, elas normalmente não aparecem (echo off do `passwd`) — mas evite fazer `cat` de arquivos de configuração que tenham senha em texto plano visível; corte esses trechos na edição ou borre com um retângulo preto.
5. Não mostre a tela de login do roteador/rede real nem configurações de firewall do seu Windows/Mac pessoal.

---

## 5. Estrutura sugerida do repositório GitHub

```
sysadmin-multiplatform-lab/
├── README.md                  # visão geral (este arquivo, adaptado)
├── docs/
│   ├── 01-network-setup.md
│   ├── 02-ssh-hardening.md
│   ├── 03-dns-bind.md
│   ├── 04-apache-vhosts.md
│   └── 05-mysql-replication.md
├── scripts/
│   ├── ares/
│   │   ├── 01-network.sh
│   │   ├── 02-users-ssh.sh
│   │   ├── 03-dns-setup.sh
│   │   ├── 04-apache-setup.sh
│   │   └── 05-mysql-setup.sh
│   └── zeus/
│       └── ... (mesma estrutura)
├── configs/                   # arquivos .conf de exemplo (SANITIZADOS)
│   ├── named.conf.example
│   ├── miempresa.conf         # vhost apache
│   └── interno.conf
├── diagrams/
│   └── architecture.png       # diagrama da rede/topologia
├── .env.example
└── .gitignore
```

---

## 6. Roteiro sugerido para o vídeo do LinkedIn (2-4 min)

1. **(15s)** Você aparece rapidamente, contextualiza: "Montei um laboratório de infraestrutura multiplataforma para praticar administração Linux em ambiente híbrido Windows + macOS."
2. **(20s)** Mostra o diagrama de arquitetura (Windows host → 2 VMs CentOS; Mac como cliente).
3. **(40s)** Terminal do Windows: cria/liga as VMs no VirtualBox/Hyper-V, mostra rede interna configurada.
4. **(40s)** Dentro da VM `ares`: rede estática, remoção do firewalld/SELinux, criação de usuários, SSH restrito.
5. **(30s)** DNS: `nslookup miempresa.com.ar` a partir do Mac, mostrando resolução correta.
6. **(30s)** Apache: abre `http://miempresa.com.ar` e `http://interno.miempresa.com.ar` no navegador do Mac, mostra os `index.html`/`index.php` corretos e o `error.html` customizado.
7. **(30s)** MySQL: login como `miempresa`, consulta simples; mostra replicação funcionando entre `ares` e `zeus` (`SHOW SLAVE STATUS`).
8. **(15s)** Encerramento: "Repositório com todos os scripts e documentação no GitHub — link nos comentários."

---

## 7. Sugestão de legenda para o post no LinkedIn

> 🖥️ Montei um laboratório de infraestrutura híbrida para praticar (e mostrar na prática) administração de sistemas em ambiente heterogêneo: **Windows** como host de virtualização, **duas VMs CentOS Stream 9** administradas via SSH, e **macOS** como estação de testes.
>
> No laboratório configurei:
> ✅ Rede estática + hardening de SSH (usuários restritos, sudo controlado)
> ✅ DNS primário/secundário (BIND) com zona própria
> ✅ Apache com múltiplos virtual hosts e páginas de erro customizadas
> ✅ MariaDB com replicação master-slave entre os dois servidores
>
> Documentação completa e scripts (sanitizados) no GitHub 👉 [link]
>
> \#SysAdmin #Infraestructure #Linux #DevOps #WindowsServer #CentOS #SysOps

---

## 8. Próximos passos que posso te ajudar a montar agora
- Scripts `.sh` completos e comentados para cada etapa (rede, SSH, DNS, Apache, MySQL) prontos para colar no repo.
- Arquivo `.env.example` e `.gitignore` prontos.
- Diagrama de arquitetura em SVG para o README/vídeo.
- Comandos de verificação (a "guía de comprobaciones" da consigna) convertidos em um script de checklist automatizado (`healthcheck.sh`).