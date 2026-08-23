#!/usr/bin/env bash
#
# local-check.sh
# ---------------------------------------------------------------------------
# Checagens que devem rodar DENTRO de cada VM (ares/zeus), não a partir do
# equipo de prueba. Uso típico, a partir do Mac/Windows:
#
#   ssh admin@ares.miempresa.com.ar 'bash -s' < scripts/local-check.sh
#   ssh admin@zeus.miempresa.com.ar 'bash -s' < scripts/local-check.sh
#
# Não requer nenhuma credencial hardcoded: usa apenas comandos locais.
# ---------------------------------------------------------------------------

set -u
GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'; NC='\033[0m'

pass=0; fail=0

check() {
    local desc="$1"; shift
    if "$@" >/tmp/local_check_out 2>&1; then
        echo -e "  [${GREEN}OK${NC}]   $desc"
        pass=$((pass+1))
    else
        echo -e "  [${RED}FAIL${NC}] $desc"
        fail=$((fail+1))
    fi
}

echo "=== Verificação local em $(hostname) ==="

check "/etc/hostname não vazio" bash -c '[ -s /etc/hostname ]'
check "/etc/hosts contém 127.0.0.1" grep -q "127.0.0.1" /etc/hosts
check "/etc/resolv.conf contém nameserver" grep -q "nameserver" /etc/resolv.conf

check "firewalld desinstalado" bash -c '! rpm -q firewalld >/dev/null 2>&1'
check "SELinux desabilitado (runtime)" bash -c '[ "$(getenforce 2>/dev/null)" = "Disabled" ]'

check "sshd_config restringe AllowUsers a root/admin" \
    bash -c 'grep -qE "^AllowUsers\s+root\s+admin" /etc/ssh/sshd_config'

check "sshd está ativo" systemctl is-active --quiet sshd
check "httpd está ativo" systemctl is-active --quiet httpd
check "mariadb está ativo" systemctl is-active --quiet mariadb

# named/bind: nome do serviço pode variar (named vs named-chroot)
if systemctl list-unit-files | grep -q '^named\.service'; then
    check "named (DNS) está ativo" systemctl is-active --quiet named
fi

# webmin
check "webmin está ativo" systemctl is-active --quiet webmin

echo ""
echo "Resumo local: ${pass} OK / ${fail} FAIL"
[ "$fail" -eq 0 ] && exit 0 || exit 1