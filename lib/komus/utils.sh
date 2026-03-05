#!/bin/bash
#==============================================================================
# utils.sh - Утилиты Komus VPN Manager
#==============================================================================
# Вспомогательные функции для работы с процессами, сетью и системными вызовами.
#==============================================================================

set -o nounset
set -o pipefail

# Guard: предотвращаем повторную загрузку
if [[ -n "${KOMUS_UTILS_LOADED:-}" ]]; then
    return 0
fi
readonly KOMUS_UTILS_LOADED=1

# Подключаем зависимости
: "${LIB_DIR:=/usr/lib/komus}"
source "$LIB_DIR/constants.sh"

#------------------------------------------------------------------------------
# Проверка наличия команды
#------------------------------------------------------------------------------
command_exists() {
    command -v "${1:-}" &>/dev/null
}

#------------------------------------------------------------------------------
# Проверка всех зависимостей
#------------------------------------------------------------------------------
check_dependencies() {
    local -a missing=()
    local -a required=("expect" "pgrep" "pkill")

    for cmd in "${required[@]}"; do
        command_exists "$cmd" || missing+=("$cmd")
    done

    if [[ ${#missing[@]} -gt 0 ]]; then
        echo "Отсутствуют зависимости: ${missing[*]}" >&2
        echo "Установите: sudo apt install ${missing[*]}" >&2
        return "$EXIT_DEPENDENCY_ERROR"
    fi

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Проверка наличия cp_client
#------------------------------------------------------------------------------
check_cp_client() {
    # Проверяем в PATH
    command_exists "$CP_CLIENT_BIN" && return "$EXIT_SUCCESS"

    # Проверяем стандартные пути
    local -a paths=(
        "/usr/bin/cp_client"
        "/usr/local/bin/cp_client"
        "/opt/CP/cp_client"
        "/opt/checkpoint/cp_client"
    )

    for path in "${paths[@]}"; do
        [[ -x "$path" ]] && return "$EXIT_SUCCESS"
    done

    return "$EXIT_DEPENDENCY_ERROR"
}

#------------------------------------------------------------------------------
# Проверка, запущен ли процесс
#------------------------------------------------------------------------------
process_running() {
    local pid="${1:-}"
    [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null
}

#------------------------------------------------------------------------------
# Получение PID по шаблону
#------------------------------------------------------------------------------
get_pid_by_pattern() {
    local pattern="${1:-}"
    pgrep -f "$pattern" 2>/dev/null | head -1
}

#------------------------------------------------------------------------------
# Ожидание завершения процесса с таймаутом
#------------------------------------------------------------------------------
wait_for_process() {
    local pid="${1:-}"
    local timeout="${2:-$DISCONNECT_TIMEOUT}"
    local count=0

    while process_running "$pid" && [[ $count -lt $timeout ]]; do
        sleep 1
        ((count++))
    done

    process_running "$pid" && return "$EXIT_TIMEOUT_ERROR"
    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Безопасное завершение процесса
#------------------------------------------------------------------------------
kill_process() {
    local pid="${1:-}"
    local signal="${2:-TERM}"
    local timeout="${3:-$DISCONNECT_TIMEOUT}"

    [[ -z "$pid" ]] && return "$EXIT_SUCCESS"
    process_running "$pid" || return "$EXIT_SUCCESS"

    # Отправляем сигнал
    kill "-$signal" "$pid" 2>/dev/null || true

    # Ждем завершения
    if wait_for_process "$pid" "$timeout"; then
        return "$EXIT_SUCCESS"
    fi

    # Принудительное завершение
    kill -9 "$pid" 2>/dev/null || true
    sleep 1

    process_running "$pid" && return "$EXIT_GENERAL_ERROR"
    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Проверка сетевого подключения
#------------------------------------------------------------------------------
check_network() {
    local host="${1:-8.8.8.8}"
    local timeout="${2:-5}"

    if command_exists ping; then
        ping -c 1 -W "$timeout" "$host" &>/dev/null
        return $?
    elif command_exists nc; then
        nc -z -w "$timeout" "$host" 53 &>/dev/null
        return $?
    else
        ip route &>/dev/null
        return $?
    fi
}

#------------------------------------------------------------------------------
# Проверка доступности VPN сервера
#------------------------------------------------------------------------------
check_vpn_server() {
    local host="${1:-}"
    local port="${2:-443}"

    [[ -z "$host" ]] && return "$EXIT_CONFIG_ERROR"

    # Проверяем DNS-резолвинг
    if command_exists host; then
        host "$host" &>/dev/null || return "$EXIT_CONNECTION_ERROR"
    elif command_exists nslookup; then
        nslookup "$host" &>/dev/null || return "$EXIT_CONNECTION_ERROR"
    elif command_exists dig; then
        dig "$host" &>/dev/null || return "$EXIT_CONNECTION_ERROR"
    fi

    # Проверяем доступность порта
    if command_exists nc; then
        nc -z -w 5 "$host" "$port" &>/dev/null || return "$EXIT_CONNECTION_ERROR"
    elif command_exists timeout; then
        timeout 5 bash -c "echo >/dev/tcp/$host/$port" 2>/dev/null \
            || return "$EXIT_CONNECTION_ERROR"
    fi

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Получение внешнего IP
#------------------------------------------------------------------------------
get_external_ip() {
    command_exists curl || return "$EXIT_GENERAL_ERROR"

    local -a services=(
        "https://api.ipify.org"
        "https://ifconfig.me"
        "https://icanhazip.com"
        "https://ipecho.net/plain"
    )

    for service in "${services[@]}"; do
        local ip
        ip=$(curl -s --connect-timeout 5 "$service" 2>/dev/null)
        if [[ -n "$ip" && "$ip" =~ $REGEX_IP ]]; then
            echo "$ip"
            return "$EXIT_SUCCESS"
        fi
    done

    return "$EXIT_GENERAL_ERROR"
}

#------------------------------------------------------------------------------
# Проверка прав root
#------------------------------------------------------------------------------
is_root() {
    [[ $EUID -eq 0 ]]
}

#------------------------------------------------------------------------------
# Получение информации о системе
#------------------------------------------------------------------------------
get_system_info() {
    local os kernel arch

    if [[ -f /etc/os-release ]]; then
        # shellcheck disable=SC1091
        source /etc/os-release
        os="${PRETTY_NAME:-${NAME:-Unknown}}"
    else
        os="Unknown"
    fi

    kernel=$(uname -r)
    arch=$(uname -m)

    echo "OS: $os"
    echo "Kernel: $kernel"
    echo "Arch: $arch"
}

#------------------------------------------------------------------------------
# Проверка, запущен ли systemd
#------------------------------------------------------------------------------
is_systemd() {
    pidof systemd &>/dev/null
}

#------------------------------------------------------------------------------
# Санитизация строки
#------------------------------------------------------------------------------
sanitize() {
    local input="${1:-}"
    echo "$input" | tr -d '[:cntrl:]' | tr -d '`$(){}[]<>|&;'
}

#------------------------------------------------------------------------------
# Экранирование строки для expect
#------------------------------------------------------------------------------
escape_for_expect() {
    local input="${1:-}"
    echo "${input//[][\$*?|\\]/\\&}"
}

#------------------------------------------------------------------------------
# Генерация случайной строки
#------------------------------------------------------------------------------
random_string() {
    local length="${1:-16}"
    tr -dc 'a-zA-Z0-9' < /dev/urandom | head -c "$length"
}

#------------------------------------------------------------------------------
# Форматирование размера файла
#------------------------------------------------------------------------------
format_size() {
    local size="${1:-0}"
    local -a units=("B" "KB" "MB" "GB" "TB")
    local unit=0

    while [[ $size -ge 1024 && $unit -lt 4 ]]; do
        size=$((size / 1024))
        ((unit++))
    done

    echo "${size} ${units[$unit]}"
}

#------------------------------------------------------------------------------
# Форматирование времени
#------------------------------------------------------------------------------
format_duration() {
    local seconds="${1:-0}"
    local days=$((seconds / 86400))
    local hours=$((seconds % 86400 / 3600))
    local minutes=$((seconds % 3600 / 60))
    local secs=$((seconds % 60))

    local result=""
    [[ $days -gt 0 ]] && result+="${days}d "
    [[ $hours -gt 0 ]] && result+="${hours}h "
    [[ $minutes -gt 0 ]] && result+="${minutes}m "
    result+="${secs}s"

    echo "$result"
}

#------------------------------------------------------------------------------
# Сравнение версий (возвращает: -1, 0, 1)
#------------------------------------------------------------------------------
version_compare() {
    local v1="${1:-0.0.0}"
    local v2="${2:-0.0.0}"

    local IFS='.'
    # shellcheck disable=SC2206
    local -a v1_parts=($v1)
    # shellcheck disable=SC2206
    local -a v2_parts=($v2)

    for i in 0 1 2; do
        local n1="${v1_parts[$i]:-0}"
        local n2="${v2_parts[$i]:-0}"

        if [[ $n1 -lt $n2 ]]; then
            echo "-1"
            return
        elif [[ $n1 -gt $n2 ]]; then
            echo "1"
            return
        fi
    done

    echo "0"
}

#------------------------------------------------------------------------------
# Проверка на наличие новой версии
#------------------------------------------------------------------------------
check_update() {
    command_exists curl || return 0

    local current_version="$KOMUS_VERSION"
    local repo_url="https://api.github.com/repos/Kundakchan/check-point-client/releases/latest"

    local latest_version
    latest_version=$(curl -s "$repo_url" 2>/dev/null | grep -oP '"tag_name":\s*"v\K[^"]+')

    if [[ -n "$latest_version" ]]; then
        local cmp
        cmp=$(version_compare "$current_version" "$latest_version")

        if [[ "$cmp" == "-1" ]]; then
            echo "Доступна новая версия: $latest_version (текущая: $current_version)"
            echo "Обновите: git pull или скачайте новый release"
            return 1
        fi
    fi

    return 0
}

#------------------------------------------------------------------------------
# Cleanup функция для trap
#------------------------------------------------------------------------------
cleanup() {
    local exit_code=$?

    release_lock 2>/dev/null || true
    stop_spinner 2>/dev/null || true

    exit $exit_code
}

#------------------------------------------------------------------------------
# Установка trap для cleanup
#------------------------------------------------------------------------------
setup_cleanup() {
    trap cleanup EXIT
    trap 'echo ""; exit 130' INT
    trap 'echo ""; exit 143' TERM
}

#------------------------------------------------------------------------------
# Спиннер - глобальные переменные
#------------------------------------------------------------------------------
SPINNER_PID=""
readonly -a SPINNER_CHARS=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏')

#------------------------------------------------------------------------------
# Запуск спиннера
#------------------------------------------------------------------------------
start_spinner() {
    local message="${1:-Loading...}"

    # Скрываем курсор
    tput civis 2>/dev/null || true

    (
        local i=0
        while true; do
            echo -ne "\r${C_CYAN}${SPINNER_CHARS[$((i % 10))]}${C_RESET} ${message}"
            sleep 0.1
            ((i++))
        done
    ) &
    SPINNER_PID=$!
}

#------------------------------------------------------------------------------
# Остановка спиннера
#------------------------------------------------------------------------------
stop_spinner() {
    if [[ -n "$SPINNER_PID" ]]; then
        kill "$SPINNER_PID" 2>/dev/null || true
        wait "$SPINNER_PID" 2>/dev/null || true
        SPINNER_PID=""
        # Восстанавливаем курсор
        tput cnorm 2>/dev/null || true
        echo -ne "\r"
    fi
}
