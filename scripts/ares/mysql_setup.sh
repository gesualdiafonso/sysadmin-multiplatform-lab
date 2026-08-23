#!/usr/bin/env bash
#
# 05-mysql-setup.sh — VM ares.miempresa.com.ar
# Instala MariaDB, define senhas de root (local/remoto), cria bases/usuários
# e habilita esta instância como MASTER de replicação para zeus.
#
# Variáveis obrigatórias (NUNCA hardcode — use .env):
#   MYSQL_ROOT_PASS_LOCAL   (ex: senha forte para root@localhost)
#   MYSQL_ROOT_PASS_REMOTE  (senha forte para root@'%')
#   MYSQL_APP_PASS          (senha do usuário "miempresa")
#   MYSQL_KIOSKO_PASS       (senha do usuário "kiosko_consulta")
#   MYSQL_INT_PASS          (senha do usuário "int_miempresa")
#   REPL_USER_PASS          (senha do usuário de replicação usado por zeus)
#   ZEUS_IP                 (para restringir o range de replicação, opcional)
#
set -euo pipefail

: "${MYSQL_ROOT_PASS_LOCAL:?defina MYSQL_ROOT_PASS_LOCAL}"
: "${MYSQL_ROOT_PASS_REMOTE:?defina MYSQL_ROOT_PASS_REMOTE}"
: "${MYSQL_APP_PASS:?defina MYSQL_APP_PASS}"
: "${MYSQL_KIOSKO_PASS:?defina MYSQL_KIOSKO_PASS}"
: "${MYSQL_INT_PASS:?defina MYSQL_INT_PASS}"
: "${REPL_USER_PASS:?defina REPL_USER_PASS}"

echo ">> Instalando MariaDB"
dnf install -y mariadb-server mariadb

echo ">> Habilitando binlog para replicação (server-id=1)"
mkdir -p /etc/my.cnf.d
cat > /etc/my.cnf.d/replication.cnf <<'EOF'
[mariadb]
server-id = 1
log-bin = /var/log/mariadb/mariadb-bin
log-bin-index = /var/log/mariadb/mariadb-bin.index
binlog-format = ROW
EOF
mkdir -p /var/log/mariadb
chown mysql:mysql /var/log/mariadb

systemctl enable --now mariadb

echo ">> Configurando senhas de root (local vs remoto) e bases/usuários"
mysql -u root <<SQL
-- root local (localhost / socket)
ALTER USER 'root'@'localhost' IDENTIFIED BY '${MYSQL_ROOT_PASS_LOCAL}';

-- root remoto (qualquer host) — cria se não existir
CREATE USER IF NOT EXISTS 'root'@'%' IDENTIFIED BY '${MYSQL_ROOT_PASS_REMOTE}';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%' WITH GRANT OPTION;

-- base miempresa
CREATE DATABASE IF NOT EXISTS miempresa;
CREATE USER IF NOT EXISTS 'miempresa'@'%' IDENTIFIED BY '${MYSQL_APP_PASS}';
GRANT ALL PRIVILEGES ON miempresa.* TO 'miempresa'@'%';

-- kiosko_consulta: somente leitura em miempresa
CREATE USER IF NOT EXISTS 'kiosko_consulta'@'%' IDENTIFIED BY '${MYSQL_KIOSKO_PASS}';
GRANT SELECT ON miempresa.* TO 'kiosko_consulta'@'%';

-- base int_miempresa
CREATE DATABASE IF NOT EXISTS int_miempresa;
CREATE USER IF NOT EXISTS 'int_miempresa'@'%' IDENTIFIED BY '${MYSQL_INT_PASS}';
GRANT ALL PRIVILEGES ON int_miempresa.* TO 'int_miempresa'@'%';

-- usuário de replicação (usado pelo zeus para se conectar como slave)
CREATE USER IF NOT EXISTS 'repl'@'%' IDENTIFIED BY '${REPL_USER_PASS}';
GRANT REPLICATION SLAVE ON *.* TO 'repl'@'%';

-- remove usuários anônimos (equivalente ao mysql_secure_installation)
DELETE FROM mysql.user WHERE User='';

FLUSH PRIVILEGES;
SQL

echo ">> Estado do binlog master (anote File e Position para configurar o slave):"
mysql -u root -p"${MYSQL_ROOT_PASS_LOCAL}" -e "SHOW MASTER STATUS\G"

echo ""
echo ">> Concluído. No zeus, rode o 04-mysql-setup.sh passando REPL_USER_PASS,"
echo "   MASTER_LOG_FILE e MASTER_LOG_POS mostrados acima."