#!/bin/bash
#==============================================================================
# constants.sh - Глобальные константы Komus VPN Manager
#==============================================================================
# Файл содержит все константы и конфигурационные значения проекта.
# Guard clause предотвращает повторную загрузку.
#==============================================================================

# Guard: предотвращаем повторную загрузку
if [[ -n "${KOMUS_CONSTANTS_LOADED:-}" ]]; then
    return 0
fi
readonly KOMUS_CONSTANTS_LOADED=1

set -o nounset

#------------------------------------------------------------------------------
# Метаданные проекта
#------------------------------------------------------------------------------
readonly KOMUS_VERSION="3.0.0"
readonly KOMUS_NAME="Komus VPN Manager"
readonly KOMUS_AUTHOR="Kundakchan"
readonly KOMUS_LICENSE="MIT"

#------------------------------------------------------------------------------
# Пути к файлам конфигурации
#------------------------------------------------------------------------------
readonly CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/komus-vpn"
readonly CONFIG_FILE="$CONFIG_DIR/config"
readonly CREDENTIALS_FILE="$CONFIG_DIR/.credentials"
readonly CREDENTIALS_ENC_FILE="$CONFIG_DIR/.credentials.enc"

#------------------------------------------------------------------------------
# Runtime директории и файлы
#------------------------------------------------------------------------------
readonly RUN_DIR="${XDG_RUNTIME_DIR:-/tmp}/komus-vpn"
readonly PID_FILE="$RUN_DIR/komus-vpn.pid"
readonly LOG_FILE="$RUN_DIR/komus-vpn.log"
readonly LOCK_FILE="$RUN_DIR/komus-vpn.lock"

#------------------------------------------------------------------------------
# Системные пути установки
#------------------------------------------------------------------------------
# LIB_DIR устанавливается из bin/komus или используется по умолчанию
: "${LIB_DIR:=/usr/lib/komus}"
readonly EXPECT_SCRIPT="$LIB_DIR/komus-connect.exp"
readonly CP_CLIENT_BIN="cp_client"

#------------------------------------------------------------------------------
# Таймауты (в секундах)
#------------------------------------------------------------------------------
readonly CONNECT_TIMEOUT=45
readonly DISCONNECT_TIMEOUT=10
readonly MAX_RETRY_ATTEMPTS=3
readonly RETRY_DELAY=5

#------------------------------------------------------------------------------
# Коды возврата
#------------------------------------------------------------------------------
readonly EXIT_SUCCESS=0
readonly EXIT_GENERAL_ERROR=1
readonly EXIT_CONFIG_ERROR=2
readonly EXIT_CONNECTION_ERROR=3
readonly EXIT_AUTH_ERROR=4
readonly EXIT_DEPENDENCY_ERROR=5
readonly EXIT_LOCK_ERROR=6
readonly EXIT_TIMEOUT_ERROR=7
readonly EXIT_RUNTIME_ERROR=8

#------------------------------------------------------------------------------
# Методы аутентификации
#------------------------------------------------------------------------------

# Функция для получения имени метода аутентификации
get_auth_method_name() {
    local method="${1:-1}"
    case "$method" in
        1) echo "Username Password" ;;
        2) echo "Local_Contractors" ;;
        3) echo "Standard" ;;
        *) echo "Unknown" ;;
    esac
}

#------------------------------------------------------------------------------
# Значения по умолчанию
#------------------------------------------------------------------------------
readonly DEFAULT_VPN_HOST="vpn-gw-2.komus.net"

#------------------------------------------------------------------------------
# Уровни логирования
#------------------------------------------------------------------------------
readonly LOG_LEVEL_DEBUG=0
readonly LOG_LEVEL_INFO=1
readonly LOG_LEVEL_WARN=2
readonly LOG_LEVEL_ERROR=3
readonly LOG_LEVEL_NONE=255

# Глобальная переменная уровня логирования (может быть переопределена)
: "${KOMUS_LOG_LEVEL:=$LOG_LEVEL_INFO}"

#------------------------------------------------------------------------------
# Права доступа к файлам
#------------------------------------------------------------------------------
readonly DIR_MODE="700"
readonly CONFIG_MODE="600"
readonly CREDENTIALS_MODE="600"
readonly SCRIPT_MODE="755"

#------------------------------------------------------------------------------
# ANSI escape коды для цветов
#------------------------------------------------------------------------------
readonly COLOR_RESET='\033[0m'
readonly COLOR_BOLD='\033[1m'
readonly COLOR_DIM='\033[2m'
readonly COLOR_BLACK='\033[0;30m'
readonly COLOR_RED='\033[0;31m'
readonly COLOR_GREEN='\033[0;32m'
readonly COLOR_YELLOW='\033[0;33m'
readonly COLOR_BLUE='\033[0;34m'
readonly COLOR_MAGENTA='\033[0;35m'
readonly COLOR_CYAN='\033[0;36m'
readonly COLOR_WHITE='\033[0;37m'
readonly COLOR_BRIGHT_RED='\033[1;31m'
readonly COLOR_BRIGHT_GREEN='\033[1;32m'
readonly COLOR_BRIGHT_YELLOW='\033[1;33m'
readonly COLOR_BRIGHT_BLUE='\033[1;34m'
readonly COLOR_BRIGHT_CYAN='\033[1;36m'

#------------------------------------------------------------------------------
# Unicode иконки
#------------------------------------------------------------------------------
readonly ICON_SUCCESS="✅"
readonly ICON_ERROR="❌"
readonly ICON_WARNING="⚠️"
readonly ICON_INFO="ℹ️"
readonly ICON_LOCK="🔐"
readonly ICON_GEAR="⚙️"
readonly ICON_KEY="🔑"
readonly ICON_USER="👤"
readonly ICON_SERVER="🌐"

#------------------------------------------------------------------------------
# Регулярные выражения для валидации
#------------------------------------------------------------------------------
readonly REGEX_HOST='^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$'
readonly REGEX_IP='^([0-9]{1,3}\.){3}[0-9]{1,3}$'
readonly REGEX_USERNAME='^[a-zA-Z0-9_.-]+$'
