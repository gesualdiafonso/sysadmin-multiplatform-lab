#!/usr/bin/env bash
#
# 03-dns-setup.sh — VM ares.miempresa.com.ar
# Instala e configura o BIND como servidor MASTER da zona miempresa.com.ar.
#
# Variáveis:
#   ARES_IP, ZEUS_IP, DOMAIN (default miempresa.com.ar), ADMIN_EMAIL_USER
#
set -euo pipefail

ARES_IP="${ARES_IP:-192.168.56.10}"
ZEUS_IP="${ZEUS_IP:-192.168.56.11}"
DOMAIN="${DOMAIN:-miempresa.com.ar}"
ADMIN_EMAIL_USER="${ADMIN_EMAIL_USER:-suapelido}"   # vira suapelido@miempresa.com.ar

echo ">> Instalando BIND"
dnf install -y bind bind-utils

NAMED_CONF=/etc/named.conf
ZONE_DIR=/var/named
ZONE_FILE="${ZONE_DIR}/${DOMAIN}.zone"

echo ">> Ajustando /etc/named.conf (listen-on, allow-query)"
cp "$NAMED_CONF" "${NAMED_CONF}.bak.$(date +%s)"
sed -i "s/listen-on port 53 { 127.0.0.1; };/listen-on port 53 { 127.0.0.1; ${ARES_IP}; };/" "$NAMED_CONF"
sed -i 's/allow-query.*{.*localhost;.*};/allow-query     { any; };/' "$NAMED_CONF"

echo ">> Adicionando declaração da zona ($DOMAIN) como master"
if ! grep -q "zone \"$DOMAIN\"" "$NAMED_CONF"; then
cat >> "$NAMED_CONF" <<EOF

zone "${DOMAIN}" IN {
    type master;
    file "${DOMAIN}.zone";
    allow-transfer { ${ZEUS_IP}; };
    also-notify { ${ZEUS_IP}; };
};
EOF
fi

echo ">> Gerando arquivo de zona: $ZONE_FILE"
SERIAL=$(date +%Y%m%d01)
cat > "$ZONE_FILE" <<EOF
\$TTL 86400
@   IN  SOA dns1.${DOMAIN}. ${ADMIN_EMAIL_USER}.${DOMAIN}. (
        ${SERIAL} ; serial
        3600       ; refresh
        1800       ; retry
        604800     ; expire
        86400 )    ; minimum

    IN  NS      dns1.${DOMAIN}.
    IN  NS      dns2.${DOMAIN}.
    IN  MX  3   mail.${DOMAIN}.

dns1        IN  A   ${ARES_IP}
dns2        IN  A   ${ZEUS_IP}
ares        IN  A   ${ARES_IP}
zeus        IN  A   ${ZEUS_IP}
@           IN  A   ${ARES_IP}
www         IN  A   ${ARES_IP}
interno     IN  A   ${ARES_IP}
mail        IN  A   ${ARES_IP}
mysql       IN  A   ${ARES_IP}
EOF

chgrp named "$ZONE_FILE"
chmod 640 "$ZONE_FILE"
restorecon "$ZONE_FILE" 2>/dev/null || true

echo ">> Validando sintaxe"
named-checkconf
named-checkzone "$DOMAIN" "$ZONE_FILE"

echo ">> Habilitando e iniciando named"
systemctl enable --now named

echo ">> Concluído. Teste com:"
echo "   nslookup ${DOMAIN} ${ARES_IP}"
echo "   nslookup interno.${DOMAIN} ${ARES_IP}"