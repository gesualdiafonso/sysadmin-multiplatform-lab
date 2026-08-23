#!/usr/bin/env bash
#
# 03-dns-setup.sh — VM zeus.miempresa.com.ar
# Instala e configura o BIND como servidor SLAVE (zona escrava) de
# miempresa.com.ar, replicando de ares via AXFR.
#
# Variáveis:
#   ARES_IP, ZEUS_IP, DOMAIN (default miempresa.com.ar)
#
set -euo pipefail

ARES_IP="${ARES_IP:-192.168.56.10}"
ZEUS_IP="${ZEUS_IP:-192.168.56.11}"
DOMAIN="${DOMAIN:-miempresa.com.ar}"

echo ">> Instalando BIND"
dnf install -y bind bind-utils

NAMED_CONF=/etc/named.conf

echo ">> Ajustando /etc/named.conf (listen-on, allow-query)"
cp "$NAMED_CONF" "${NAMED_CONF}.bak.$(date +%s)"
sed -i "s/listen-on port 53 { 127.0.0.1; };/listen-on port 53 { 127.0.0.1; ${ZEUS_IP}; };/" "$NAMED_CONF"
sed -i 's/allow-query.*{.*localhost;.*};/allow-query     { any; };/' "$NAMED_CONF"

echo ">> Adicionando declaração da zona ($DOMAIN) como SLAVE"
if ! grep -q "zone \"$DOMAIN\"" "$NAMED_CONF"; then
cat >> "$NAMED_CONF" <<EOF

zone "${DOMAIN}" IN {
    type slave;
    masters { ${ARES_IP}; };
    file "slaves/${DOMAIN}.zone";
};
EOF
fi

echo ">> Validando sintaxe"
named-checkconf

echo ">> Habilitando e iniciando named"
systemctl enable --now named

echo ">> Aguardando transferência de zona (AXFR) de ares..."
sleep 5
ls -la "/var/named/slaves/${DOMAIN}.zone" 2>/dev/null || \
    echo "   (ainda sem arquivo local — verifique 'allow-transfer' em ares e conectividade)"

echo ">> Concluído. Teste com:"
echo "   nslookup ${DOMAIN} ${ZEUS_IP}"
echo "   dig @${ZEUS_IP} ${DOMAIN} AXFR   # deve trazer a zona completa"