#!/bin/bash
#==============================================================================
# config.sh - Управление конфигурацией Komus VPN Manager
#==============================================================================
# Модуль отвечает за загрузку/сохранение конфигурации, управление
# учётными данными и валидацию настроек.
#==============================================================================

set -o nounset
set -o pipefail

# Guard: предотвращаем повторную загрузку
if [[ -n "${KOMUS_CONFIG_LOADED:-}" ]]; then
    return 0
fi
readonly KOMUS_CONFIG_LOADED=1

# Подключаем зависимости
: "${LIB_DIR:=/usr/lib/komus}"
source "$LIB_DIR/constants.sh"

#------------------------------------------------------------------------------
# Глобальные переменные конфигурации
#------------------------------------------------------------------------------
VPN_HOST=""
VPN_USER=""
AUTH_METHOD=""
CONFIG_VERSION="1"

#------------------------------------------------------------------------------
# Инициализация runtime окружения
#------------------------------------------------------------------------------
init_runtime() {
    if [[ ! -d "$RUN_DIR" ]]; then
        mkdir -p "$RUN_DIR" || return "$EXIT_RUNTIME_ERROR"
        chmod "$DIR_MODE" "$RUN_DIR" || return "$EXIT_RUNTIME_ERROR"
    fi
    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Проверка существования конфигурации
#------------------------------------------------------------------------------
is_configured() {
    [[ -f "$CONFIG_FILE" && -f "$CREDENTIALS_FILE" ]]
}

#------------------------------------------------------------------------------
# Проверка валидности конфигурации
#------------------------------------------------------------------------------
is_config_valid() {
    load_config || return "$EXIT_CONFIG_ERROR"

    # Проверяем обязательные поля
    [[ -z "$VPN_HOST" ]] && return "$EXIT_CONFIG_ERROR"
    [[ -z "$VPN_USER" ]] && return "$EXIT_CONFIG_ERROR"
    [[ -z "$AUTH_METHOD" ]] && return "$EXIT_CONFIG_ERROR"

    # Валидация форматов
    validate_host "$VPN_HOST" || return "$EXIT_CONFIG_ERROR"
    validate_username "$VPN_USER" || return "$EXIT_CONFIG_ERROR"
    validate_auth_method "$AUTH_METHOD" || return "$EXIT_CONFIG_ERROR"

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Загрузка конфигурации
#------------------------------------------------------------------------------
load_config() {
    [[ ! -f "$CONFIG_FILE" ]] && return "$EXIT_CONFIG_ERROR"

    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        # Пропускаем комментарии и пустые строки
        [[ "$key" =~ ^[[:space:]]*# ]] && continue
        [[ -z "$key" ]] && continue

        # Удаляем кавычки и пробелы
        value="${value#\"}"
        value="${value%\"}"
        value="${value#\'}"
        value="${value%\'}"
        value="${value#"${value%%[![:space:]]*}"}"
        value="${value%"${value##*[![:space:]]}"}"

        # Безопасное присваивание через case
        case "$key" in
            VPN_HOST)     VPN_HOST="$value" ;;
            VPN_USER)     VPN_USER="$value" ;;
            AUTH_METHOD)  AUTH_METHOD="$value" ;;
            CONFIG_VERSION) CONFIG_VERSION="$value" ;;
        esac
    done < "$CONFIG_FILE"

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Сохранение конфигурации
#------------------------------------------------------------------------------
save_config() {
    # Создаём директорию с правильными правами
    if [[ ! -d "$CONFIG_DIR" ]]; then
        mkdir -p "$CONFIG_DIR" || return "$EXIT_RUNTIME_ERROR"
        chmod "$DIR_MODE" "$CONFIG_DIR" || return "$EXIT_RUNTIME_ERROR"
    fi

    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    cat > "$CONFIG_FILE" << EOF
# Komus VPN Manager Configuration
# Версия конфигурации: $CONFIG_VERSION
# Создан: $timestamp
# Внимание: не редактируйте этот файл вручную, используйте 'komus config'

CONFIG_VERSION="$CONFIG_VERSION"
VPN_HOST="$VPN_HOST"
VPN_USER="$VPN_USER"
AUTH_METHOD="$AUTH_METHOD"
EOF

    chmod "$CONFIG_MODE" "$CONFIG_FILE" || return "$EXIT_RUNTIME_ERROR"
    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Получение пароля
#------------------------------------------------------------------------------
get_password() {
    if [[ -f "$CREDENTIALS_FILE" ]]; then
        cat "$CREDENTIALS_FILE" 2>/dev/null || return "$EXIT_CONFIG_ERROR"
    elif [[ -f "$CREDENTIALS_ENC_FILE" ]]; then
        decrypt_password || return "$EXIT_CONFIG_ERROR"
    else
        return "$EXIT_CONFIG_ERROR"
    fi
}

#------------------------------------------------------------------------------
# Сохранение пароля
#------------------------------------------------------------------------------
save_password() {
    local password="${1:-}"

    [[ -z "$password" ]] && return "$EXIT_CONFIG_ERROR"

    # Создаём директорию если не существует
    if [[ ! -d "$CONFIG_DIR" ]]; then
        mkdir -p "$CONFIG_DIR" || return "$EXIT_RUNTIME_ERROR"
        chmod "$DIR_MODE" "$CONFIG_DIR" || return "$EXIT_RUNTIME_ERROR"
    fi

    # Сохраняем пароль с безопасными правами
    echo "$password" > "$CREDENTIALS_FILE" || return "$EXIT_RUNTIME_ERROR"
    chmod "$CREDENTIALS_MODE" "$CREDENTIALS_FILE" || return "$EXIT_RUNTIME_ERROR"

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Шифрование пароля (опционально, через openssl)
#------------------------------------------------------------------------------
encrypt_password() {
    command -v openssl &>/dev/null || return "$EXIT_GENERAL_ERROR"
    [[ ! -f "$CREDENTIALS_FILE" ]] && return "$EXIT_CONFIG_ERROR"

    local password
    password=$(get_password) || return "$EXIT_CONFIG_ERROR"

    echo "$password" | openssl enc -aes-256-cbc -salt -pbkdf2 \
        -pass pass:"$HOSTNAME-$USER" \
        -out "$CREDENTIALS_ENC_FILE" 2>/dev/null || return "$EXIT_GENERAL_ERROR"

    chmod "$CREDENTIALS_MODE" "$CREDENTIALS_ENC_FILE" || return "$EXIT_RUNTIME_ERROR"
    rm -f "$CREDENTIALS_FILE" || return "$EXIT_RUNTIME_ERROR"

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Расшифровка пароля
#------------------------------------------------------------------------------
decrypt_password() {
    command -v openssl &>/dev/null || return "$EXIT_GENERAL_ERROR"
    [[ ! -f "$CREDENTIALS_ENC_FILE" ]] && return "$EXIT_CONFIG_ERROR"

    openssl enc -aes-256-cbc -d -salt -pbkdf2 \
        -pass pass:"$HOSTNAME-$USER" \
        -in "$CREDENTIALS_ENC_FILE" 2>/dev/null || return "$EXIT_GENERAL_ERROR"

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Валидация хоста
#------------------------------------------------------------------------------
validate_host() {
    local host="${1:-}"
    [[ -n "$host" ]] && { [[ "$host" =~ $REGEX_HOST ]] || [[ "$host" =~ $REGEX_IP ]]; }
}

#------------------------------------------------------------------------------
# Валидация имени пользователя
#------------------------------------------------------------------------------
validate_username() {
    local username="${1:-}"
    [[ -n "$username" ]] && [[ "$username" =~ $REGEX_USERNAME ]]
}

#------------------------------------------------------------------------------
# Валидация метода аутентификации
#------------------------------------------------------------------------------
validate_auth_method() {
    local method="${1:-}"
    [[ -n "$method" ]] && [[ "$method" =~ ^[1-3]$ ]]
}

#------------------------------------------------------------------------------
# Сброс конфигурации
#------------------------------------------------------------------------------
reset_config() {
    rm -rf "$CONFIG_DIR" 2>/dev/null || true
    rm -rf "$RUN_DIR" 2>/dev/null || true

    VPN_HOST=""
    VPN_USER=""
    AUTH_METHOD=""
    CONFIG_VERSION="1"

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Экспорт конфигурации (резервное копирование)
#------------------------------------------------------------------------------
export_config() {
    local output_file="${1:-komus-vpn-backup-$(date +%Y%m%d_%H%M%S).tar.gz}"

    is_configured || return "$EXIT_CONFIG_ERROR"

    tar -czf "$output_file" -C "$(dirname "$CONFIG_DIR")" "$(basename "$CONFIG_DIR")" 2>/dev/null \
        || return "$EXIT_GENERAL_ERROR"

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Импорт конфигурации из резервной копии
#------------------------------------------------------------------------------
import_config() {
    local input_file="${1:-}"

    [[ -z "$input_file" || ! -f "$input_file" ]] && return "$EXIT_CONFIG_ERROR"

    # Создаём резервную копию текущей конфигурации
    if [[ -d "$CONFIG_DIR" ]]; then
        mv "$CONFIG_DIR" "${CONFIG_DIR}.backup.$(date +%s)" 2>/dev/null || true
    fi

    # Распаковываем новую конфигурацию
    tar -xzf "$input_file" -C "$(dirname "$CONFIG_DIR")" 2>/dev/null \
        || return "$EXIT_GENERAL_ERROR"

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Acquire lock (с использованием flock)
#------------------------------------------------------------------------------
acquire_lock() {
    init_runtime || return "$EXIT_RUNTIME_ERROR"

    # Создаём FD для lock файла
    exec 200>"$LOCK_FILE" || return "$EXIT_LOCK_ERROR"

    # Пытаемся получить эксклюзивный lock без блокировки
    if ! flock -n 200; then
        exec 200>&- 2>/dev/null || true
        return "$EXIT_LOCK_ERROR"
    fi

    return "$EXIT_SUCCESS"
}

#------------------------------------------------------------------------------
# Release lock
#------------------------------------------------------------------------------
release_lock() {
    flock -u 200 2>/dev/null || true
    exec 200>&- 2>/dev/null || true
}
