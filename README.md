# Portfolio Project: Linux Infrastructure Administration (CentOS 9) via Windows + macOS

> Multi-platform lab: Windows (host/hypervisor) + macOS (test client) managing two CentOS Stream 9 VMs with DNS, Apache (virtual hosts), MariaDB (master-slave replication), and basic remote-access hardening (SSH).

Based on a final Operating Systems exam, adapted to demonstrate **SysAdmin / Infrastructure / SysOps** skills across three operating systems: Windows, macOS, and Linux.

---

## 1. Why this architecture

| Machine | Role | What it demonstrates |
|---|---|---|
| **Windows** | Host/hypervisor for the 2 VMs (Hyper-V or VirtualBox) + WSL2 for auxiliary scripts | Windows virtualization administration, PowerShell, WSL2, virtual networking |
| **macOS** | "Test client" — tests SSH, DNS, HTTP, MySQL | Native Unix terminal usage, network diagnostic tools |
| **VM#1 `ares`** | CentOS Stream 9 minimal | Primary DNS, Apache (2 vhosts), MariaDB master |
| **VM#2 `zeus`** | CentOS Stream 9 minimal | Secondary DNS (slave zone), MariaDB slave (replication) |

Infrastructure recruiters value seeing you move between three terminals — that's what separates "I know how to use Linux" from "I know how to administer a real heterogeneous environment."

---

## 2. Environment setup

### 2.1 On Windows (host)
1. Enable virtualization: **Hyper-V** (Windows Pro/Enterprise) or install **VirtualBox** (works on any edition — recommended for portability and because it's easier to show on video).
2. Download the **CentOS Stream 9 (minimal)** ISO.
3. Create an **isolated internal network** (Host-only Adapter in VirtualBox, or "Internal Network" in Hyper-V) — this keeps the VMs off the internet and off your real Wi-Fi.
4. Create the two VMs (`ares` and `zeus`), 1-2 GB RAM, 15-20 GB disk each, minimal install.
5. Install **WSL2** (`wsl --install`) — useful for running bash automation/checking scripts straight from Windows, and it's an extra point to show in the video/README ("I manage via PowerShell and via WSL2").

### 2.2 On macOS (test client)
- The native terminal already has `ssh`, `dig`/`nslookup`, `curl`, `ping`, `mysql` (or install via `brew install mysql-client`).
- This is the "test rig" from the original assignment: you use the Mac only to **test/validate** what you configured on Windows+VMs, not to host anything.

### 2.3 Connectivity
- Set static IPs on the VMs (e.g. `192.168.56.10` for `ares`, `192.168.56.11` for `zeus`) on the hypervisor's internal network.
- Enable sharing that internal network with the Mac (if they're on separate physical networks, use a lightweight VPN like **Tailscale** between Windows and Mac to simulate "real remote access" without exposing anything to the public internet — a great security talking point for the video).

---

## 3. Step by step (mapped to the original assignment)

### VM#1 — `ares.miempresa.com.ar`

**Network**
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

**Users and SSH** — ⚠️ see section 4 (password sanitization before recording/publishing)
```bash
useradd admin && passwd admin
usermod -aG wheel admin      # full sudo

useradd jlopez && passwd jlopez

# /etc/ssh/sshd_config
AllowUsers root admin
systemctl restart sshd
```

**Tools**
```bash
dnf install -y epel-release
dnf install -y webmin mc
```

**DNS (BIND)** — zone `miempresa.com.ar` with the required records (NS, MX, A for `dns1`, `dns2`, `ares`, `zeus`, `www`, `interno`, `mail`, `mysql`).

**Apache** — two VirtualHosts (`miempresa.com.ar` and `interno.miempresa.com.ar`), with `ErrorDocument 404 /error.html` and a different `DirectoryIndex` on each (`index.html` vs `index.php`), per the assignment's table.

**MariaDB** — users `miempresa`, `kiosko_consulta` (read-only via `SELECT`), `int_miempresa`, plus replication configured as master.

### VM#2 — `zeus.miempresa.com.ar`
- Same network/SSH/hardening baseline.
- DNS as a **slave zone** of `miempresa.com.ar`.
- MariaDB configured as a **slave**, replicating the `miempresa` database from `ares`.

> I can break the full step-by-step for each command (BIND, Apache vhosts, MySQL replication) into separate files in the repo (`docs/01-network.md`, `docs/02-ssh.md`, `docs/03-dns.md`, `docs/04-apache.md`, `docs/05-mysql.md`) if you'd like — that keeps the README clean, and each topic can also become an individual LinkedIn post.

---

## 4. IMPORTANT — Sanitize before recording/publishing

Your concern is spot on. Before recording the video or uploading anything to GitHub:

**Never expose:**
- Real passwords (the assignment deliberately uses weak ones like `1234`/`dificil` — **swap in strong passwords for your real setup**, and in the video/repo use placeholders like `<YOUR_PASSWORD_HERE>` or environment variables).
- Real public IPs, private SSH keys, `id_rsa`, `authorized_keys`, `/etc/shadow` files.
- Webmin tokens, database hashes, `.my.cnf` dumps.
- Any screenshot/clip showing your real public IP or Wi-Fi network name.

**How to do this in practice:**
1. **Repository:** upload only **scripts/templates** (`.conf`, `.sh` files), never real generated data. Use variables (`$DB_PASS`, `${ADMIN_PASS}`) read from a `.env` that stays in `.gitignore`.
2. Add a `.gitignore` covering: `*.log`, `.env`, `*.pem`, `id_rsa*`, `*.sql` (real dumps).
3. **Video:** record on an isolated network (host-only, no NAT to the internet) — that way even if an IP shows on screen, it's a private one (`192.168.x.x`) with no value to an attacker.
4. Passwords typed in the terminal during recording usually don't show (echo is off for `passwd`) — but avoid `cat`-ing config files with plaintext passwords visible; cut those parts in editing or blur them out with a black box.
5. Don't show your router's/real network's login screen or your personal Windows/Mac firewall settings.

---

## 5. Suggested GitHub repository structure

```
sysadmin-multiplatform-lab/
├── README.md                  # overview (this file, adapted)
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
│       └── ... (same structure)
├── configs/                   # example .conf files (SANITIZED)
│   ├── named.conf.example
│   ├── miempresa.conf         # apache vhost
│   └── interno.conf
├── diagrams/
│   └── architecture.png       # network/topology diagram
├── .env.example
└── .gitignore
```

---

## 6. Suggested video script for LinkedIn (2-4 min)

1. **(15s)** Quick intro on camera, context: "I built a multi-platform infrastructure lab to practice Linux administration in a hybrid Windows + macOS environment."
2. **(20s)** Show the architecture diagram (Windows host → 2 CentOS VMs; Mac as the client).
3. **(40s)** Windows terminal: create/boot the VMs in VirtualBox/Hyper-V, show the internal network configured.
4. **(40s)** Inside the `ares` VM: static networking, firewalld/SELinux removed, user creation, restricted SSH.
5. **(30s)** DNS: `nslookup miempresa.com.ar` from the Mac, showing correct resolution.
6. **(30s)** Apache: open `http://miempresa.com.ar` and `http://interno.miempresa.com.ar` in the Mac's browser, show the correct `index.html`/`index.php` and the custom `error.html`.
7. **(30s)** MySQL: log in as `miempresa`, run a simple query; show replication working between `ares` and `zeus` (`SHOW SLAVE STATUS`).
8. **(15s)** Closing: "Repository with all the scripts and docs on GitHub — link in the comments."

---

## 7. Suggested LinkedIn caption

> 🖥️ I built a hybrid infrastructure lab to practice (and show, in practice) system administration in a heterogeneous environment: **Windows** as the virtualization host, **two CentOS Stream 9 VMs** managed over SSH, and **macOS** as the testing workstation.
>
> In the lab I set up:
> ✅ Static networking + SSH hardening (restricted users, controlled sudo)
> ✅ Primary/secondary DNS (BIND) with its own zone
> ✅ Apache with multiple virtual hosts and custom error pages
> ✅ MariaDB with master-slave replication between the two servers
>
> Full documentation and (sanitized) scripts on GitHub 👉 [link]
>
> \#SysAdmin #Infrastructure #Linux #DevOps #WindowsServer #CentOS #SysOps

---

## 8. Next steps I can help you set up now
- Complete, commented `.sh` scripts for each step (network, SSH, DNS, Apache, MySQL) ready to drop into the repo.
- A ready-to-use `.env.example` and `.gitignore`.
- An SVG architecture diagram for the README/video.
- The verification commands (the assignment's "checklist guide") converted into an automated checklist script (`healthcheck.sh`).