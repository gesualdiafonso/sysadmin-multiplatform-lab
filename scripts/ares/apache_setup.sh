#!/usr/bin/env bash
#
# 04-apache-setup.sh — VM ares.miempresa.com.ar
# Instala Apache + PHP e configura os dois virtual hosts da consigna.
#
# Variáveis:
#   DOMAIN (default miempresa.com.ar), ADMIN_EMAIL_USER
#
set -euo pipefail

DOMAIN="${DOMAIN:-miempresa.com.ar}"
INTERNO_HOST="${INTERNO_HOST:-interno.${DOMAIN}}"
ADMIN_EMAIL_USER="${ADMIN_EMAIL_USER:-suapelido}"

echo ">> Instalando Apache e PHP"
dnf install -y httpd php php-common

echo ">> Criando estrutura de diretórios"
mkdir -p "/server/${DOMAIN}/public/htdocs"
mkdir -p "/server/interno.${DOMAIN}/public/htdocs"

echo ">> Criando conteúdo de teste (conforme tabela da consigna)"
cat > "/server/${DOMAIN}/public/htdocs/error.html"      <<< "El archivo no existe - BIEN"
cat > "/server/${DOMAIN}/public/htdocs/index.html"       <<< "Soy el index.html - BIEN"
cat > "/server/${DOMAIN}/public/htdocs/index.php"        <<< "<?php echo 'Soy el index.php - MAL'; ?>"

cat > "/server/interno.${DOMAIN}/public/htdocs/error.html" <<< "El archivo no existe - BIEN"
cat > "/server/interno.${DOMAIN}/public/htdocs/index.html" <<< "Soy el index.html - MAL"
cat > "/server/interno.${DOMAIN}/public/htdocs/index.php"  <<< "<?php echo 'Soy el index.php - BIEN'; ?>"

chown -R apache:apache /server
chmod -R 755 /server

echo ">> Escrevendo virtual host: ${DOMAIN}"
cat > "/etc/httpd/conf.d/${DOMAIN}.conf" <<EOF
<VirtualHost *:80>
    ServerName ${DOMAIN}
    ServerAlias www.${DOMAIN}
    ServerAdmin ${ADMIN_EMAIL_USER}@${DOMAIN}
    DocumentRoot /server/${DOMAIN}/public/htdocs
    DirectoryIndex index.html
    ErrorDocument 404 /error.html

    <Directory /server/${DOMAIN}/public/htdocs>
        AllowOverride All
        Require all granted
    </Directory>

    ErrorLog  /var/log/httpd/${DOMAIN}-error.log
    CustomLog /var/log/httpd/${DOMAIN}-access.log combined
</VirtualHost>
EOF

echo ">> Escrevendo virtual host: interno.${DOMAIN}"
cat > "/etc/httpd/conf.d/interno.${DOMAIN}.conf" <<EOF
<VirtualHost *:80>
    ServerName interno.${DOMAIN}
    ServerAdmin ${ADMIN_EMAIL_USER}@${DOMAIN}
    DocumentRoot /server/interno.${DOMAIN}/public/htdocs
    DirectoryIndex index.php
    ErrorDocument 404 /error.html

    <Directory /server/interno.${DOMAIN}/public/htdocs>
        AllowOverride All
        Require all granted
    </Directory>

    ErrorLog  /var/log/httpd/interno.${DOMAIN}-error.log
    CustomLog /var/log/httpd/interno.${DOMAIN}-access.log combined
</VirtualHost>
EOF

echo ">> Validando configuração"
apachectl configtest

echo ">> Habilitando e iniciando httpd"
systemctl enable --now httpd

echo ">> Concluído. Teste a partir do equipo de prueba com:"
echo "   curl http://${DOMAIN}/index.html"
echo "   curl http://${DOMAIN}/index.php"
echo "   curl http://interno.${DOMAIN}/index.html"
echo "   curl http://interno.${DOMAIN}/index.php"