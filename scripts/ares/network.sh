#!/usr/bin/env bash
#
# 01-network.sh — VM ares.miempresa.com.ar
# Configura IP estático, remove firewalld e desabilita SELinux.
#
# Uso: ./01-network.sh
# Variáveis (defina antes ou exporte via .env):
#   ARES_IP, ARES_PREFIX (ex: 24), ARES_GATEWAY, ARES_DNS, ARES_IFACE
#
set -euo pipefail

ARES_IP="${ARES_IP:-192.168.56.10}"
ARES_PREFIX="${ARES_PREFIX:-24}"
ARES_GATEWAY="${ARES_GATEWAY:-192.168.56.1}"
ARES_DNS="${ARES_DNS:-192.168.56.10}"   # ares é seu próprio DNS primário
IFACE="${ARES_IFACE:-$(nmcli -t -f DEVICE con show --active | head -n1)}"

echo ">> Configurando interface: $IFACE"

nmcli con mod "$IFACE" ipv4.addresses "${ARES_IP}/${ARES_PREFIX}"
nmcli con mod "$IFACE" ipv4.gateway "$ARES_GATEWAY"
nmcli con mod "$IFACE" ipv4.dns "$ARES_DNS"
nmcli con mod "$IFACE" ipv4.method manual
nmcli con mod "$IFACE" connection.autoconnect yes
nmcli con up "$IFACE"

echo ">> Definindo hostname"
hostnamectl set-hostname ares.miempresa.com.ar

echo ">> Removendo firewalld"
dnf remove -y firewalld || true

echo ">> Desabilitando SELinux (runtime + persistente)"
setenforce 0 || true
sed -i 's/^SELINUX=.*/SELINUX=disabled/' /etc/selinux/config

echo ">> Rede configurada:"
ip -4 addr show "$IFACE"
echo ">> ATENÇÃO: reinicie a VM para que o SELinux disabled seja aplicado 100%."