#!/usr/bin/env bash
#
# 01-network.sh — VM zeus.miempresa.com.ar
#
set -euo pipefail

ZEUS_IP="${ZEUS_IP:-192.168.56.11}"
ZEUS_PREFIX="${ZEUS_PREFIX:-24}"
ZEUS_GATEWAY="${ZEUS_GATEWAY:-192.168.56.1}"
ARES_IP="${ARES_IP:-192.168.56.10}"   # zeus usa ares como DNS primário
IFACE="${ZEUS_IFACE:-$(nmcli -t -f DEVICE con show --active | head -n1)}"

echo ">> Configurando interface: $IFACE"

nmcli con mod "$IFACE" ipv4.addresses "${ZEUS_IP}/${ZEUS_PREFIX}"
nmcli con mod "$IFACE" ipv4.gateway "$ZEUS_GATEWAY"
nmcli con mod "$IFACE" ipv4.dns "$ARES_IP"
nmcli con mod "$IFACE" ipv4.method manual
nmcli con mod "$IFACE" connection.autoconnect yes
nmcli con up "$IFACE"

echo ">> Definindo hostname"
hostnamectl set-hostname zeus.miempresa.com.ar

echo ">> Removendo firewalld"
dnf remove -y firewalld || true

echo ">> Desabilitando SELinux"
setenforce 0 || true
sed -i 's/^SELINUX=.*/SELINUX=disabled/' /etc/selinux/config

echo ">> Rede configurada:"
ip -4 addr show "$IFACE"
echo ">> ATENÇÃO: reinicie a VM para o SELinux disabled ser aplicado 100%."