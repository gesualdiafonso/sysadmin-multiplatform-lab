#!/usr/bin/env bash
#
# 02-users-ssh.sh — VM ares.miempresa.com.ar
# Cria usuários, configura sudo, restringe SSH e instala webmin + mc.
#
# Variáveis obrigatórias (não hardcode senhas no script — use .env):
#   ROOT_PASS, ADMIN_PASS, JLOPEZ_PASS
#
set -euo pipefail

: "${ROOT_PASS:?defina ROOT_PASS no ambiente/.env antes de rodar}"
: "${ADMIN_PASS:?defina ADMIN_PASS no ambiente/.env antes de rodar}"
: "${JLOPEZ_PASS:?defina JLOPEZ_PASS no ambiente/.env antes de rodar}"

echo ">> Alterando senha do root"
echo "root:${ROOT_PASS}" | chpasswd

echo ">> Criando usuário admin (sudo total via wheel)"
id admin &>/dev/null || useradd -m -s /bin/bash admin
echo "admin:${ADMIN_PASS}" | chpasswd
usermod -aG wheel admin

echo ">> Criando usuário jlopez (sem sudo, sem SSH)"
id jlopez &>/dev/null || useradd -m -s /bin/bash jlopez
echo "jlopez:${JLOPEZ_PASS}" | chpasswd

echo ">> Restringindo acesso SSH a root e admin"
SSHD_CONFIG=/etc/ssh/sshd_config
if grep -q '^AllowUsers' "$SSHD_CONFIG"; then
    sed -i 's/^AllowUsers.*/AllowUsers root admin/' "$SSHD_CONFIG"
else
    echo "AllowUsers root admin" >> "$SSHD_CONFIG"
fi
systemctl restart sshd
systemctl enable sshd

echo ">> Instalando EPEL (necessário para mc)"
dnf install -y epel-release

echo ">> Instalando mc (Midnight Commander)"
dnf install -y mc

echo ">> Instalando Webmin (repositório oficial)"
curl -fsSL https://raw.githubusercontent.com/webmin/webmin/master/webmin-setup-repo.sh | sh -s -- -f
dnf install -y webmin
systemctl enable --now webmin

echo ">> Concluído. Teste com:"
echo "   ssh admin@ares.miempresa.com.ar"
echo "   ssh admin@ares.miempresa.com.ar 'sudo whoami'   # deve retornar root"
echo "   ssh jlopez@ares.miempresa.com.ar                # deve ser recusado"