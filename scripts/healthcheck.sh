#!/usr/bin/env bash
#
# healthcheck.sh
# ---------------------------------------------------------------------------
# Checklist automatizado do laboratório "sysadmin-multiplatform-lab".
# Converte a "guía de comprobaciones" da consigna original em um script
# executável a partir do equipo de prueba (macOS / WSL2 / Linux).
#
# Não contém nenhuma senha real: todo dado sensível é lido de variáveis
# de ambiente (ver .env.example). Rode assim:
#
#   cp .env.example .env      # preencha com seus valores reais (NÃO versionar)
#   set -a && source .env && set +a
#   ./healthcheck.sh
#
# Ou defina as variáveis inline antes de chamar o script:
#
#   ARES_IP=192.168.56.10 ZEUS_IP=192.168.56.11 DOMAIN=miempresa.com.ar ./healthcheck.sh
#
# ---------------------------------------------------------------------------

set -u

# ---------------------------------------------------------------------------
# 0. Configuração (via variáveis de ambiente, com defaults de exemplo)
# ---------------------------------------------------------------------------
ARES_IP="${ARES_IP:-192.168.56.10}"
ZEUS_IP="${ZEUS_IP:-192.168.56.11}"
ARES_HOST="${ARES_HOST:-ares.miempresa.com.ar}"
ZEUS_HOST="${ZEUS_HOST:-zeus.miempresa.com.ar}"
DOMAIN="${DOMAIN:-miempresa.com.ar}"
INTERNO_HOST="${INTERNO_HOST:-interno.miempresa.com.ar}"

SSH_USERS=("root" "admin" "jlopez")
SSH_PORT="${SSH_PORT:-22}"

# Credenciais lidas de ambiente — NUNCA hardcode aqui.
# Ex.: export MYSQL_ROOT_PASS='...' ; export MYSQL_APP_USER='miempresa' ; export MYSQL_APP_PASS='...'
MYSQL_ROOT_PASS="${MYSQL_ROOT_PASS:-}"
MYSQL_APP_USER="${MYSQL_APP_USER:-miempresa}"
MYSQL_APP_PASS="${MYSQL_APP_PASS:-}"
MYSQL_APP_DB="${MYSQL_APP_DB:-miempresa}"

WEBMIN_PORT="${WEBMIN_PORT:-10000}"

# Timeouts para não travar o script se algo estiver fora do ar
PING_TIMEOUT=2
CURL_TIMEOUT=4
SSH_TIMEOUT=5

# ---------------------------------------------------------------------------
# 1. Utilitários de saída
# ---------------------------------------------------------------------------
GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'

TOTAL=0
PASS=0
FAIL=0

section() {
    echo ""
    echo -e "${BLUE}=== $1 ===${NC}"
}

check() {
    # check "descrição" <comando a avaliar como sucesso/falha>
    local desc="$1"
    shift
    TOTAL=$((TOTAL+1))
    if "$@" >/tmp/healthcheck_out 2>&1; then
        echo -e "  [${GREEN}OK${NC}]   $desc"
        PASS=$((PASS+1))
        return 0
    else
        echo -e "  [${RED}FAIL${NC}] $desc"
        FAIL=$((FAIL+1))
        return 1
    fi
}

info() {
    echo -e "  ${YELLOW}i${NC}  $1"
}

# Detecta se um host suporta um dado usuário via ssh (sem senha, assume chave
# ou vai pedir senha interativamente — ver seção 5).
ssh_ok() {
    local user="$1" host="$2"
    ssh -o BatchMode=yes -o ConnectTimeout="$SSH_TIMEOUT" -o StrictHostKeyChecking=no \
        -p "$SSH_PORT" "${user}@${host}" "echo ok" 2>/dev/null | grep -q ok
}

# ---------------------------------------------------------------------------
# 2. Verificação de arquivos locais (rodar isto DENTRO de cada VM via ssh,
#    ou copie este bloco para um script separado a executar localmente nelas)
# ---------------------------------------------------------------------------
check_local_files() {
    local host_label="$1"
    section "Arquivos de configuração — $host_label"

    check "/etc/hostname existe e não está vazio" \
        bash -c '[ -s /etc/hostname ]'

    check "/etc/hosts contém localhost" \
        bash -c 'grep -q "127.0.0.1" /etc/hosts'

    check "/etc/resolv.conf contém nameserver" \
        bash -c 'grep -q "nameserver" /etc/resolv.conf'

    echo ""
    info "hostname atual: $(hostname 2>/dev/null || echo 'N/D')"
}

# ---------------------------------------------------------------------------
# 3. Conectividade (ICMP) — a partir do equipo de prueba
# ---------------------------------------------------------------------------
check_connectivity() {
    section "Conectividade (equipo de prueba -> VMs)"

    check "Prueba -> ares ($ARES_IP)" \
        ping -c 1 -W "$PING_TIMEOUT" "$ARES_IP"

    check "Prueba -> zeus ($ZEUS_IP)" \
        ping -c 1 -W "$PING_TIMEOUT" "$ZEUS_IP"

    info "Para validar VM1<->VM2 e VM->INTERNET, rode dentro de cada VM:"
    info "  ping -c1 $ZEUS_IP   (desde ares)"
    info "  ping -c1 $ARES_IP   (desde zeus)"
    info "  ping -c1 8.8.8.8    (opcional, conectividade externa)"
}

# ---------------------------------------------------------------------------
# 4. DNS
# ---------------------------------------------------------------------------
check_dns() {
    section "DNS — zona $DOMAIN"

    local names=(
        "$DOMAIN"
        "www.$DOMAIN"
        "$INTERNO_HOST"
        "$ARES_HOST"
        "$ZEUS_HOST"
        "dns1.$DOMAIN"
        "dns2.$DOMAIN"
        "mail.$DOMAIN"
        "mysql.$DOMAIN"
    )

    for name in "${names[@]}"; do
        check "nslookup $name" \
            bash -c "nslookup '$name' '$ARES_IP' >/tmp/healthcheck_out 2>&1"
    done

    check "ping resolve $DOMAIN" \
        ping -c 1 -W "$PING_TIMEOUT" "$DOMAIN"

    check "ping resolve $INTERNO_HOST" \
        ping -c 1 -W "$PING_TIMEOUT" "$INTERNO_HOST"
}

# ---------------------------------------------------------------------------
# 5. SSH — login remoto e restrição de usuários
# ---------------------------------------------------------------------------
check_ssh() {
    section "SSH — acesso remoto (usuários permitidos)"

    for user in "${SSH_USERS[@]}"; do
        check "login SSH permitido: $user@$ARES_HOST" \
            ssh_ok "$user" "$ARES_IP"
    done

    info "jlopez deve conseguir logar via console/local, mas NÃO via SSH"
    info "  (o AllowUsers do sshd_config só deve listar root e admin)."
    if ssh_ok "jlopez" "$ARES_IP"; then
        echo -e "  [${RED}ATENÇÃO${NC}] jlopez conseguiu logar via SSH — revisar AllowUsers!"
    else
        echo -e "  [${GREEN}OK${NC}]   jlopez bloqueado via SSH, como esperado"
    fi

    info "Teste manual recomendado (não automatizável com segurança):"
    info "  ssh admin@$ARES_HOST 'sudo whoami'   # deve retornar 'root'"
    info "  ssh admin@$ARES_HOST 'su - -c whoami'"
}

# ---------------------------------------------------------------------------
# 6. Webmin
# ---------------------------------------------------------------------------
check_webmin() {
    section "Webmin"

    for host in "$ARES_IP" "$ZEUS_IP"; do
        check "Webmin responde em https://$host:$WEBMIN_PORT" \
            curl -sk --max-time "$CURL_TIMEOUT" -o /dev/null -w '%{http_code}' \
                "https://$host:$WEBMIN_PORT" | grep -qE '200|401|302'
    done
}

# ---------------------------------------------------------------------------
# 7. Apache — os 6 casos da tabela da consigna
# ---------------------------------------------------------------------------
check_apache() {
    section "Apache — Virtual Hosts"

    declare -A expectations=(
        ["http://$DOMAIN/"]="200"
        ["http://$DOMAIN/error.html"]="200"
        ["http://$DOMAIN/index.html"]="200"
        ["http://$DOMAIN/index.php"]="404"
        ["http://$INTERNO_HOST/"]="200"
        ["http://$INTERNO_HOST/error.html"]="200"
        ["http://$INTERNO_HOST/index.html"]="404"
        ["http://$INTERNO_HOST/index.php"]="200"
    )

    for url in "${!expectations[@]}"; do
        expected="${expectations[$url]}"
        code=$(curl -s --max-time "$CURL_TIMEOUT" -o /dev/null -w '%{http_code}' "$url")
        TOTAL=$((TOTAL+1))
        if [ "$code" = "$expected" ]; then
            echo -e "  [${GREEN}OK${NC}]   $url  -> HTTP $code (esperado $expected)"
            PASS=$((PASS+1))
        else
            echo -e "  [${RED}FAIL${NC}] $url  -> HTTP $code (esperado $expected)"
            FAIL=$((FAIL+1))
        fi
    done

    info "Nota: index.php sem PHP interpretado pode retornar 200 com o"
    info "código-fonte cru em vez de 404 — ajuste os códigos esperados"
    info "conforme seu comportamento real de DirectoryIndex."
}

# ---------------------------------------------------------------------------
# 8. MySQL / MariaDB
# ---------------------------------------------------------------------------
check_mysql() {
    section "MySQL / MariaDB"

    if ! command -v mysql >/dev/null 2>&1; then
        info "cliente 'mysql' não encontrado no equipo de prueba — pulando testes de MySQL."
        info "  macOS: brew install mysql-client"
        return
    fi

    check "root SEM senha deve FALHAR (acesso remoto)" \
        bash -c "! mysql -h '$ARES_IP' -u root --connect-timeout=$CURL_TIMEOUT -e 'SELECT 1;' 2>/dev/null"

    if [ -n "$MYSQL_ROOT_PASS" ]; then
        check "root COM senha (via env MYSQL_ROOT_PASS) deve funcionar" \
            mysql -h "$ARES_IP" -u root -p"$MYSQL_ROOT_PASS" --connect-timeout="$CURL_TIMEOUT" -e "SELECT 1;"
    else
        info "MYSQL_ROOT_PASS não definida — pulando teste de login root autenticado."
    fi

    if [ -n "$MYSQL_APP_PASS" ]; then
        check "usuário '$MYSQL_APP_USER' acessa base '$MYSQL_APP_DB'" \
            mysql -h "$ARES_IP" -u "$MYSQL_APP_USER" -p"$MYSQL_APP_PASS" \
                --connect-timeout="$CURL_TIMEOUT" -D "$MYSQL_APP_DB" -e "SELECT 1;"
    else
        info "MYSQL_APP_PASS não definida — pulando teste de login de aplicação."
    fi

    info "Replicação (rodar manualmente dentro de zeus, requer login local):"
    info "  mysql -u root -p -e 'SHOW SLAVE STATUS\\G' | grep -E 'Slave_IO_Running|Slave_SQL_Running'"
    info "  Ambos devem estar como 'Yes'."
}

# ---------------------------------------------------------------------------
# 9. Execução
# ---------------------------------------------------------------------------
main() {
    echo -e "${BLUE}##########################################################${NC}"
    echo -e "${BLUE}#  Healthcheck - Laboratorio sysadmin-multiplatform-lab #${NC}"
    echo -e "${BLUE}##########################################################${NC}"
    info "ares: $ARES_HOST ($ARES_IP)   |   zeus: $ZEUS_HOST ($ZEUS_IP)   |   domínio: $DOMAIN"

    check_connectivity
    check_dns
    check_ssh
    check_webmin
    check_apache
    check_mysql

    echo ""
    section "Resumo"
    echo -e "  Total de checagens: $TOTAL"
    echo -e "  ${GREEN}Sucesso: $PASS${NC}"
    echo -e "  ${RED}Falhas:  $FAIL${NC}"

    if [ "$FAIL" -eq 0 ]; then
        echo -e "\n${GREEN}Todos os checks passaram. Ambiente OK para gravação/demo.${NC}"
        exit 0
    else
        echo -e "\n${YELLOW}Existem itens pendentes — revise antes de gravar o vídeo.${NC}"
        exit 1
    fi
}

# Bloco opcional: se você quiser rodar as checagens de arquivos locais,
# copie a função check_local_files para um script separado (ex.: local-check.sh)
# e execute DENTRO de cada VM via SSH, assim:
#   ssh admin@$ARES_HOST 'bash -s' < local-check.sh
# Isso é intencionalmente separado do healthcheck.sh principal porque este
# roda a partir do equipo de prueba (fora das VMs).

main "$@"