#!/usr/bin/env bash
#
# 04-mysql-setup.sh — VM zeus.miempresa.com.ar
# Instala MariaDB, define senhas de root e configura esta instância como
# SLAVE, replicando a base "miempresa" a partir de ares.
#
# Variáveis obrigatórias:
#   MYSQL_ROOT_PASS_LOCAL, MYSQL_ROOT_PASS_REMOTE
#   ARES_IP
#   REPL_USER_PASS       (mesma senha do usuário 'repl' criado em ares)
#   MASTER_LOG_FILE      (valor de "File" retornado por SHOW MASTER STATUS em ares)
#   MASTER_LOG_POS       (valor de "Position" retornado por SHOW MASTER STATUS em ares)
#
set -euo pipefail

: "${MYSQL_ROOT_PASS_LOCAL:?defina MYSQL_ROOT_PASS_LOCAL}"
: "${MYSQL_ROOT_PASS_REMOTE:?defina MYSQL_ROOT_PASS_REMOTE}"
: "${ARES_IP:?defina ARES_IP}"
: "${REPL_USER_PASS:?defina REPL_USER_PASS (mesma senha usada em ares)}"
: "${MASTER_LOG_FILE:?defina MASTER_LOG_FILE (de SHOW MASTER STATUS em ares)}"
: "${MASTER_LOG_POS:?defina MASTER_LOG_POS (de SHOW MASTER STATUS em ares)}"

echo ">> Instalando MariaDB"
dnf install -y mariadb-server mariadb

echo ">> Configurando server-id=2 (slave)"
mkdir -p /etc/my.cnf.d
cat > /etc/my.cnf.d/replication.cnf <<'EOF'
[mariadb]
server-id = 2
relay-log = /var/log/mariadb/relay-bin
read-only = 1
EOF
mkdir -p /var/log/mariadb
chown mysql:mysql /var/log/mariadb

systemctl enable --now mariadb

echo ">> Configurando senhas de root e criando a base local 'miempresa'"
mysql -u root <<SQL
ALTER USER 'root'@'localhost' IDENTIFIED BY '${MYSQL_ROOT_PASS_LOCAL}';
CREATE USER IF NOT EXISTS 'root'@'%' IDENTIFIED BY '${MYSQL_ROOT_PASS_REMOTE}';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%' WITH GRANT OPTION;
CREATE DATABASE IF NOT EXISTS miempresa;
DELETE FROM mysql.user WHERE User='';
FLUSH PRIVILEGES;
SQL

echo ">> Apontando este servidor como SLAVE de ares (${ARES_IP})"
mysql -u root -p"${MYSQL_ROOT_PASS_LOCAL}" <<SQL
STOP SLAVE;
CHANGE MASTER TO
    MASTER_HOST='${ARES_IP}',
    MASTER_USER='repl',
    MASTER_PASSWORD='${REPL_USER_PASS}',
    MASTER_LOG_FILE='${MASTER_LOG_FILE}',
    MASTER_LOG_POS=${MASTER_LOG_POS};
START SLAVE;
SQL

sleep 2
echo ">> Status da replicação:"
mysql -u root -p"${MYSQL_ROOT_PASS_LOCAL}" -e "SHOW SLAVE STATUS\G" | \
    grep -E "Slave_IO_Running|Slave_SQL_Running|Last_IO_Error|Last_SQL_Error"

echo ""
echo ">> Se Slave_IO_Running e Slave_SQL_Running estiverem 'Yes', a replicação está OK."
echo ">> Teste criando uma tabela em ares e confirmando que aparece aqui:"
echo "   (em ares)  mysql -u root -p -e \"USE miempresa; CREATE TABLE teste(id INT);\""
echo "   (em zeus)  mysql -u root -p -e \"USE miempresa; SHOW TABLES;\""