#!/bin/bash
#==============================================================================
# connection.sh - Управление VPN подключением
#==============================================================================
# Модуль управляет установлением, отключением и мониторингом VPN соединения.
#==============================================================================

set -o nounset
set -o pipefail

# Guard: предотвращаем повторную загрузку
if [[ -n "${KOMUS_CONNECTION_LOADED:-}" ]]; then
    return 0
fi
readonly KOMUS_CONNECTION_LOADED=1

# Подключаем зависимости
: "${LIB_DIR:=/usr/lib/komus}"
source "$LIB_DIR/constants.sh"
source "$LIB_DIR/config.sh"
source "$LIB_DIR/ui.sh"
source "$LIB_DIR/utils.sh"

#------------------------------------------------------------------------------
# Проверка статуса подключения
#------------------------------------------------------------------------------
is_connected() {
    load_config || return "$EXIT_GENERAL_ERROR"

    # Проверяем PID файл
    if [[ -f "$PID_FILE" ]]; then
        local pid
        pid=$(cat "$PID_FILE" 2>/dev/null)
        if [[ -n "$pid" ]] && process_running "$pid"; then
            # Процесс запущен, но проверяем также лог на успешное подключение
            if [[ -f "$LOG_FILE" ]]; then
                # Проверяем на наличие успешного подключения (IP адрес)
                if grep -qE "IP: [0-9]+\.[0-9]+\.[0-9]+\.[0-9]+" "$LOG_FILE" 2>/dev/null; then
                    return "$EXIT_SUCCESS"
                fi
                # Проверяем на наличие ошибки аутентификации
                if grep -qE "(Authentication failed|Access denied|wrong user name|Authentication error)" "$LOG_FILE" 2>/dev/null; then
                    return "$EXIT_GENERAL_ERROR"
                fi
            fi
        fi
    fi

    return "$EXIT_GENERAL_ERROR"
}

#------------------------------------------------------------------------------
# Получение PID процесса VPN
#------------------------------------------------------------------------------
get_vpn_pid() {
    # Проверяем PID файл
    if [[ -f "$PID_FILE" ]]; then
        local pid
        pid=$(cat "$PID_FILE" 2>/dev/null)
        if [[ -n "$pid" ]] && process_running "$pid"; then
            echo "$pid"
            return "$EXIT_SUCCESS"
        fi
    fi

    # Ищем процесс по шаблону
    load_config || return "$EXIT_GENERAL_ERROR"
    if [[ -n "${VPN_HOST:-}" ]]; then
        pgrep -f "cp_client.*${VPN_HOST}" 2>/dev/null | head -1
    fi
}

#------------------------------------------------------------------------------
# Подключение к VPN
#------------------------------------------------------------------------------
connect() {
    local retry_count=0
    local max_retries="${KOMUS_MAX_RETRIES:-$MAX_RETRY_ATTEMPTS}"

    # Инициализируем runtime
    init_runtime || return "$EXIT_RUNTIME_ERROR"

    # Проверяем конфигурацию
    if ! is_configured; then
        print_warning "Конфигурация не найдена. Запуск мастера настройки..."
        echo ""
        run_setup_wizard || return "$EXIT_GENERAL_ERROR"
    fi

    # Загружаем конфигурацию
    load_config || return "$EXIT_CONFIG_ERROR"

    # Проверяем, не подключены ли уже
    if is_connected; then
        print_warning "VPN уже подключен"
        show_status
        return "$EXIT_SUCCESS"
    fi

    # Проверяем зависимости
    check_dependencies || return "$EXIT_DEPENDENCY_ERROR"

    # Проверяем cp_client
    if ! check_cp_client; then
        print_error "cp_client не найден. Установите Check Point VPN клиент."
        return "$EXIT_DEPENDENCY_ERROR"
    fi

    # Проверяем expect-скрипт
    if [[ ! -f "$EXPECT_SCRIPT" ]]; then
        print_error "Expect-скрипт не найден: $EXPECT_SCRIPT"
        return "$EXIT_DEPENDENCY_ERROR"
    fi

    # Получаем пароль
    local password
    password=$(get_password)

    if [[ -z "$password" ]]; then
        print_error "Пароль не найден. Выполните: komus config"
        return "$EXIT_CONFIG_ERROR"
    fi

    # Проверяем доступность сервера
    print_info "Проверка доступности сервера: $VPN_HOST"
    if ! check_vpn_server "$VPN_HOST"; then
        print_warning "Сервер $VPN_HOST недоступен. Проверьте сеть."
        if ! confirm "Попробовать подключиться все равно?"; then
            return "$EXIT_CONNECTION_ERROR"
        fi
    fi

    # Попытки подключения с ретраями
    while [[ $retry_count -lt $max_retries ]]; do
        if [[ $retry_count -gt 0 ]]; then
            print_warning "Попытка $((retry_count + 1)) из $max_retries"
            sleep "$RETRY_DELAY"
        fi

        print_info "Подключение к VPN: $VPN_HOST"
        print_info "Пользователь: $VPN_USER"
        print_info "Метод аутентификации: $(get_auth_method_name "$AUTH_METHOD")"

        if run_expect_script "$password"; then
            return "$EXIT_SUCCESS"
        fi

        ((retry_count++))
    done

    print_error "Не удалось подключиться после $max_retries попыток"
    print_info "Проверьте лог: $LOG_FILE"
    return "$EXIT_CONNECTION_ERROR"
}

#------------------------------------------------------------------------------
# Запуск expect-скрипта
#------------------------------------------------------------------------------
run_expect_script() {
    local password="${1:-}"

    # Очищаем лог
    : > "$LOG_FILE"

    # Запускаем expect в фоне
    VPN_HOST="$VPN_HOST" \
    VPN_USER="$VPN_USER" \
    VPN_PASS="$password" \
    AUTH_METHOD="$AUTH_METHOD" \
    nohup expect -f "$EXPECT_SCRIPT" >> "$LOG_FILE" 2>&1 &

    local pid=$!
    echo "$pid" > "$PID_FILE"

    # Показываем прогресс подключения
    print_info "Ожидание подключения..."

    local count=0
    local spinner_chars=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏')
    local spinner_index=0

    while [[ $count -lt $CONNECT_TIMEOUT ]]; do
        sleep 1
        ((count++))

        # Проверяем лог на ошибки аутентификации
        if [[ -f "$LOG_FILE" ]]; then
            if grep -qE "(Authentication failed|Access denied|wrong user name|Authentication error)" "$LOG_FILE" 2>/dev/null; then
                echo ""
                print_error "Ошибка аутентификации"
                print_info "Проверьте логин и пароль"
                show_log_tail 10
                return "$EXIT_AUTH_ERROR"
            fi
        fi

        # Проверяем успешное подключение
        if is_connected; then
            echo ""
            print_success "VPN подключен!"
            _show_connection_details
            return "$EXIT_SUCCESS"
        fi

        # Проверяем, не упал ли процесс
        if ! process_running "$pid"; then
            echo ""
            print_error "Процесс завершился с ошибкой"
            print_info "Лог: $LOG_FILE"
            echo ""
            show_log_tail 20
            return "$EXIT_CONNECTION_ERROR"
        fi

        # Показываем спиннер каждые 3 секунды
        if [[ $((count % 3)) -eq 0 ]]; then
            printf "\r${C_CYAN}%s${C_RESET} Подключение... %ds" \
                "${spinner_chars[$spinner_index]}" "$count"
            spinner_index=$(( (spinner_index + 1) % ${#spinner_chars[@]} ))
        fi
    done

    echo ""
    print_error "Таймаут подключения ($CONNECT_TIMEOUT сек)"
    print_info "Проверьте лог: $LOG_FILE"
    show_log_tail 15
    return "$EXIT_TIMEOUT_ERROR"
}

#------------------------------------------------------------------------------
# Показ деталей подключения
#------------------------------------------------------------------------------
_show_connection_details() {
    local pid
    pid=$(get_vpn_pid)
    print_status "PID" "$pid"

    # Показываем IP из лога
    if [[ -f "$LOG_FILE" ]]; then
        local ip
        ip=$(grep -oP 'IP:\s*\K[0-9.]+' "$LOG_FILE" 2>/dev/null | tail -1)
        if [[ -n "$ip" ]]; then
            print_status "IP" "$ip"
        fi
    fi

    # Показываем время работы
    if [[ -n "$pid" ]]; then
        local uptime
        uptime=$(ps -o etimes= -p "$pid" 2>/dev/null | tr -d ' ')
        if [[ -n "$uptime" ]]; then
            print_status "Время работы" "$(format_duration "$uptime")"
        fi
    fi

    print_status "Log" "$LOG_FILE"
}

#------------------------------------------------------------------------------
# Отключение от VPN
#------------------------------------------------------------------------------
disconnect() {
    load_config || return "$EXIT_GENERAL_ERROR"

    if ! is_connected; then
        print_warning "VPN не был подключен"
        rm -f "$PID_FILE" 2>/dev/null || true
        return "$EXIT_SUCCESS"
    fi

    print_info "Отключение от VPN..."

    local pid
    pid=$(get_vpn_pid)

    if [[ -n "$pid" ]]; then
        if kill_process "$pid" "TERM" "$DISCONNECT_TIMEOUT"; then
            print_success "VPN отключен"
        else
            print_warning "Принудительное завершение процесса"
            kill_process "$pid" "KILL" 5
            print_success "VPN отключен (принудительно)"
        fi
    fi

    # Удаляем PID файл
    rm -f "$PID_FILE" 2>/dev/null || true

    # Убиваем все процессы cp_client если остались
    if [[ -n "${VPN_HOST:-}" ]]; then
        pkill -f "cp_client.*${VPN_HOST}" 2>/dev/null || true
    fi

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Переподключение
#------------------------------------------------------------------------------
reconnect() {
    print_info "Переподключение VPN..."
    disconnect
    sleep 2
    connect
}

#------------------------------------------------------------------------------
# Показать статус
#------------------------------------------------------------------------------
show_status() {
    load_config || return "$EXIT_GENERAL_ERROR"

    print_header "Статус $KOMUS_NAME"

    # Секция настроек
    print_subheader "Настройки"

    if is_configured; then
        print_status "Хост" "${VPN_HOST:-не задан}"
        print_status "Логин" "${VPN_USER:-не задан}"
        print_status "Метод" "$(get_auth_method_name "$AUTH_METHOD")"
        [[ -n "${CONFIG_VERSION:-}" ]] && print_status "Версия конфига" "$CONFIG_VERSION"
    else
        print_warning "Не настроено"
    fi

    echo ""

    # Секция подключения
    print_subheader "Подключение"

    if is_connected; then
        print_success "VPN подключен"
        _show_connection_details

        # Показываем последние строки лога
        if [[ -f "$LOG_FILE" ]]; then
            echo ""
            print_info "Последние записи лога:"
            show_log_tail 5
        fi
    else
        print_error "VPN не подключен"
    fi

    echo ""

    # Секция безопасности
    print_subheader "Безопасность"
    _show_security_status
    echo ""
}

#------------------------------------------------------------------------------
# Показ статуса безопасности
#------------------------------------------------------------------------------
_show_security_status() {
    if [[ -f "$CREDENTIALS_FILE" ]]; then
        local perms
        perms=$(stat -c '%a' "$CREDENTIALS_FILE" 2>/dev/null)
        if [[ "$perms" == "600" ]]; then
            print_status "Пароль" "Настроен ✓" "success"
        else
            print_status "Пароль" "Неверные права: $perms" "warning"
        fi
    else
        print_status "Пароль" "Не настроен" "warning"
    fi

    local dir_perms
    dir_perms=$(stat -c '%a' "$CONFIG_DIR" 2>/dev/null)
    if [[ "$dir_perms" == "700" ]]; then
        print_status "Директория конфига" "Защищена ✓" "success"
    else
        print_status "Директория конфига" "Неверные права: $dir_perms" "warning"
    fi
}

#------------------------------------------------------------------------------
# Показать последние строки лога
#------------------------------------------------------------------------------
show_log_tail() {
    local lines="${1:-10}"

    if [[ -f "$LOG_FILE" ]]; then
        tail -n "$lines" "$LOG_FILE" | while IFS= read -r line; do
            echo "   $line"
        done
    fi
}

#------------------------------------------------------------------------------
# Мониторинг подключения
#------------------------------------------------------------------------------
monitor_connection() {
    local interval="${1:-5}"

    print_info "Мониторинг VPN подключения (Ctrl+C для выхода)"
    echo ""

    while true; do
        clear
        print_header "Мониторинг VPN"

        if is_connected; then
            print_success "VPN подключен"
            print_status "PID" "$(get_vpn_pid)"
            print_status "Время" "$(date '+%H:%M:%S')"
        else
            print_error "VPN не подключен"
        fi

        sleep "$interval"
    done
}

#------------------------------------------------------------------------------
# Диагностика
#------------------------------------------------------------------------------
diagnose() {
    print_header "Диагностика VPN"

    # Проверяем зависимости
    print_subheader "Зависимости"
    _diagnose_dependencies

    # Проверяем VPN клиент
    print_subheader "VPN Клиент"
    _diagnose_vpn_client

    # Проверяем конфигурацию
    print_subheader "Конфигурация"
    _diagnose_config

    # Проверяем сеть
    print_subheader "Сеть"
    _diagnose_network

    # Проверяем текущее подключение
    print_subheader "Подключение"
    _diagnose_connection

    echo ""
}

#------------------------------------------------------------------------------
# Диагностика зависимостей
#------------------------------------------------------------------------------
_diagnose_dependencies() {
    local -a deps=("expect" "pgrep" "pkill" "curl")
    for dep in "${deps[@]}"; do
        if command_exists "$dep"; then
            print_status "$dep" "Установлен ✓" "success"
        else
            print_status "$dep" "Не установлен" "error"
        fi
    done
}

#------------------------------------------------------------------------------
# Диагностика VPN клиента
#------------------------------------------------------------------------------
_diagnose_vpn_client() {
    if check_cp_client; then
        print_status "cp_client" "$CP_CLIENT_BIN ✓" "success"
    else
        print_status "cp_client" "Не найден" "error"
    fi
}

#------------------------------------------------------------------------------
# Диагностика конфигурации
#------------------------------------------------------------------------------
_diagnose_config() {
    if [[ -d "$CONFIG_DIR" ]]; then
        print_status "Директория" "$CONFIG_DIR" "success"

        if [[ -f "$CONFIG_FILE" ]]; then
            print_status "Файл конфига" "Существует ✓" "success"
        else
            print_status "Файл конфига" "Не найден" "warning"
        fi

        if [[ -f "$CREDENTIALS_FILE" ]]; then
            print_status "Файл пароля" "Существует ✓" "success"
        else
            print_status "Файл пароля" "Не найден" "warning"
        fi
    else
        print_status "Директория конфига" "Не существует" "warning"
    fi
}

#------------------------------------------------------------------------------
# Диагностика сети
#------------------------------------------------------------------------------
_diagnose_network() {
    if check_network; then
        print_status "Интернет" "Доступен ✓" "success"
    else
        print_status "Интернет" "Недоступен" "error"
    fi

    load_config || return
    if [[ -n "${VPN_HOST:-}" ]]; then
        if check_vpn_server "$VPN_HOST"; then
            print_status "VPN сервер" "Доступен ✓" "success"
        else
            print_status "VPN сервер" "Недоступен" "warning"
        fi
    fi
}

#------------------------------------------------------------------------------
# Диагностика подключения
#------------------------------------------------------------------------------
_diagnose_connection() {
    if is_connected; then
        print_status "Статус" "Подключен ✓" "success"
        print_status "PID" "$(get_vpn_pid)"
    else
        print_status "Статус" "Не подключен" "info"
    fi
}

#------------------------------------------------------------------------------
# Запуск мастера настройки
#------------------------------------------------------------------------------
run_setup_wizard() {
    source "$LIB_DIR/wizard.sh"
    setup_wizard
}
