#!/usr/bin/env bash
#
# run-all.sh — VM zeus.miempresa.com.ar
# Executa os scripts 01-03 em sequência. O 04-mysql-setup.sh é chamado
# separadamente porque depende de MASTER_LOG_FILE/MASTER_LOG_POS obtidos
# DEPOIS de rodar o 05-mysql-setup.sh em ares.
#
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

for step in 01-network.sh 02-users-ssh.sh 03-dns-setup.sh; do
    echo ""
    echo "############################################"
    echo "# Executando: $step"
    echo "############################################"
    bash "${DIR}/${step}"
done

echo ""
echo ">> Setup básico de zeus concluído."
echo ">> Antes de rodar 04-mysql-setup.sh:"
echo "   1. Rode scripts/ares/05-mysql-setup.sh em ares"
echo "   2. Copie o File/Position do 'SHOW MASTER STATUS' para MASTER_LOG_FILE/MASTER_LOG_POS no .env"
echo "   3. source .env && bash ${DIR}/04-mysql-setup.sh"