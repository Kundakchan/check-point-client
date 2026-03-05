#!/bin/bash
#==============================================================================
# ui.sh - Пользовательский интерфейс Komus VPN Manager
#==============================================================================
# Модуль отвечает за цветной вывод, интерактивные диалоги и форматирование.
#==============================================================================

set -o nounset

# Guard: предотвращаем повторную загрузку
if [[ -n "${KOMUS_UI_LOADED:-}" ]]; then
    return 0
fi
readonly KOMUS_UI_LOADED=1

# Подключаем константы
: "${LIB_DIR:=/usr/lib/komus}"
source "$LIB_DIR/constants.sh"

#------------------------------------------------------------------------------
# Глобальные переменные цветов
#------------------------------------------------------------------------------
C_RED=""
C_GREEN=""
C_YELLOW=""
C_BLUE=""
C_MAGENTA=""
C_CYAN=""
C_RESET=""
C_BOLD=""
C_DIM=""

#------------------------------------------------------------------------------
# Проверка поддержки цветов
#------------------------------------------------------------------------------
supports_color() {
    # Проверяем переменную окружения для отключения цветов
    [[ "${KOMUS_NO_COLOR:-}" == "1" ]] && return 1

    # Проверяем, что stdout - это терминал
    [[ -t 1 ]] || return 1

    # Проверяем TERM
    [[ -z "${TERM:-}" ]] && return 1

    case "$TERM" in
        xterm*|rxvt*|screen*|linux*|ansi|vt100|putty*|tmux*)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

#------------------------------------------------------------------------------
# Инициализация цветов
#------------------------------------------------------------------------------
init_colors() {
    if supports_color; then
        C_RED="$COLOR_RED"
        C_GREEN="$COLOR_GREEN"
        C_YELLOW="$COLOR_YELLOW"
        C_BLUE="$COLOR_BLUE"
        C_MAGENTA="$COLOR_MAGENTA"
        C_CYAN="$COLOR_CYAN"
        C_RESET="$COLOR_RESET"
        C_BOLD="$COLOR_BOLD"
        C_DIM="$COLOR_DIM"
    else
        # Очищаем цвета для отключения
        C_RED=""
        C_GREEN=""
        C_YELLOW=""
        C_BLUE=""
        C_MAGENTA=""
        C_CYAN=""
        C_RESET=""
        C_BOLD=""
        C_DIM=""
    fi
}

# Инициализируем цвета при загрузке
init_colors

#------------------------------------------------------------------------------
# Базовые функции вывода
#------------------------------------------------------------------------------
print_success() { echo -e "${C_GREEN}${ICON_SUCCESS} $1${C_RESET}"; }
print_error()   { echo -e "${C_RED}${ICON_ERROR} $1${C_RESET}" >&2; }
print_warning() { echo -e "${C_YELLOW}${ICON_WARNING}  $1${C_RESET}"; }
print_info()    { echo -e "${C_BLUE}${ICON_INFO}  $1${C_RESET}"; }
print_ask()     { echo -e "${C_CYAN}${ICON_LOCK} $1${C_RESET}"; }
print_config()  { echo -e "${C_MAGENTA}${ICON_GEAR}  $1${C_RESET}"; }

#------------------------------------------------------------------------------
# Заголовок (большой)
#------------------------------------------------------------------------------
print_header() {
    local title="$1"
    local width=${2:-56}
    local padding

    padding=$(( (width - 2 - ${#title}) / 2 ))
    local right_padding=$(( width - 2 - padding - ${#title} ))

    echo ""
    echo -e "${C_MAGENTA}$(printf '═%.0s' $(seq 1 "$width"))${C_RESET}"
    printf "${C_MAGENTA}║${C_RESET}${C_BOLD}%*s${C_RESET}${C_BOLD}%s${C_RESET}${C_BOLD}%*s${C_RESET}${C_MAGENTA}║${C_RESET}\n" \
        "$padding" "" "$title" "$right_padding" ""
    echo -e "${C_MAGENTA}$(printf '═%.0s' $(seq 1 "$width"))${C_RESET}"
    echo ""
}

#------------------------------------------------------------------------------
# Подзаголовок
#------------------------------------------------------------------------------
print_subheader() {
    local title="$1"
    echo ""
    echo -e "${C_CYAN}${C_BOLD}── $title ──${C_RESET}"
    echo ""
}

#------------------------------------------------------------------------------
# Разделитель
#------------------------------------------------------------------------------
print_separator() {
    local char="${1:─}"
    local width="${2:-50}"
    echo -e "${C_DIM}$(printf '%s' "$char%.0s" $(seq 1 "$width"))${C_RESET}"
}

#------------------------------------------------------------------------------
# Блок информации
#------------------------------------------------------------------------------
print_info_block() {
    local title="$1"
    shift
    local lines=("$@")
    local width=52
    local max_line_len=0

    # Находим максимальную длину строки
    for line in "${lines[@]}"; do
        [[ ${#line} -gt $max_line_len ]] && max_line_len=${#line}
    done
    [[ $max_line_len -gt $((width - 4)) ]] && width=$((max_line_len + 4))

    echo ""
    echo -e "${C_BLUE}┌$(printf '─%.0s' $(seq 1 $((width - 2))))┐${C_RESET}"
    printf "${C_BLUE}│${C_RESET}${C_BOLD} %s${C_RESET}%*s${C_BLUE}│${C_RESET}\n" "$title" $((width - 3 - ${#title})) ""
    
    for line in "${lines[@]}"; do
        printf "${C_BLUE}│${C_RESET} %s%*s${C_BLUE}│${C_RESET}\n" "$line" $((width - 3 - ${#line})) ""
    done

    echo -e "${C_BLUE}└$(printf '─%.0s' $(seq 1 $((width - 2))))┘${C_RESET}"
    echo ""
}

#------------------------------------------------------------------------------
# Вывод статуса с иконкой
#------------------------------------------------------------------------------
print_status() {
    local label="$1"
    local value="$2"
    local status="${3:-normal}"

    local prefix=""
    local color=""
    case "$status" in
        success) prefix="$ICON_SUCCESS "; color="$C_GREEN" ;;
        error)   prefix="$ICON_ERROR ";   color="$C_RED" ;;
        warning) prefix="$ICON_WARNING "; color="$C_YELLOW" ;;
        info)    prefix="$ICON_INFO ";    color="$C_BLUE" ;;
        *)       prefix="";               color="" ;;
    esac

    if [[ -n "$color" ]]; then
        printf "   ${C_BOLD}%-15s${C_RESET} ${color}%s%s${C_RESET}\n" "$label:" "$prefix" "$value"
    else
        printf "   ${C_BOLD}%-15s${C_RESET} %s%s\n" "$label:" "$prefix" "$value"
    fi
}

#------------------------------------------------------------------------------
# Меню выбора
#------------------------------------------------------------------------------
show_menu() {
    local title="$1"
    shift
    local -a options=("$@")

    print_subheader "$title"

    local i=1
    for opt in "${options[@]}"; do
        echo -e "  ${C_GREEN}$i${C_RESET}) $opt"
        ((i++))
    done
    echo ""
}

#------------------------------------------------------------------------------
# Интерактивный ввод
#------------------------------------------------------------------------------
prompt_input() {
    local prompt="$1"
    local default="${2:-}"
    local result

    if [[ -n "$default" ]]; then
        echo -e "${C_CYAN}→ ${prompt}${C_RESET}" >&2
        echo -e "   ${C_DIM}По умолчанию: ${default}${C_RESET}" >&2
        read -r -p "   Введите значение [Enter для default]: " result >&2
        result="${result:-$default}"
    else
        echo -e "${C_CYAN}→ ${prompt}${C_RESET}" >&2
        read -r -p "   Введите значение: " result >&2
    fi

    printf '%s\n' "$result"
}

#------------------------------------------------------------------------------
# Интерактивный ввод пароля
#------------------------------------------------------------------------------
prompt_password() {
    local prompt="${1:-Введите пароль}"
    local result confirm

    while true; do
        echo -e "${C_CYAN}→ ${prompt}${C_RESET}" >&2
        read -rs -p "   Пароль: " result >&2
        echo "" >&2
        read -rs -p "   Подтверждение: " confirm >&2
        echo "" >&2

        if [[ "$result" == "$confirm" && -n "$result" ]]; then
            printf '%s\n' "$result"
            return 0
        else
            print_error "Пароли не совпадают или пусты. Попробуйте снова."
            echo "" >&2
        fi
    done
}

#------------------------------------------------------------------------------
# Подтверждение действия
#------------------------------------------------------------------------------
confirm() {
    local prompt="${1:-Продолжить?}"
    local default="${2:-n}"
    local yn

    if [[ "$default" == "y" ]]; then
        read -r -p "$prompt [Y/n]: " yn
        [[ -z "$yn" || "$yn" =~ ^[Yy]$ ]]
    else
        read -r -p "$prompt [y/N]: " yn
        [[ "$yn" =~ ^[Yy]$ ]]
    fi
}

#------------------------------------------------------------------------------
# Пауза
#------------------------------------------------------------------------------
pause() {
    local message="${1:-Нажмите Enter для продолжения...}"
    echo ""
    read -r -p "$message"
}

#------------------------------------------------------------------------------
# Логирование с уровнем важности
#------------------------------------------------------------------------------
log() {
    local level="$1"
    local message="$2"
    local timestamp

    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    # Записываем в лог-файл
    if [[ -d "$(dirname "$LOG_FILE")" ]]; then
        echo "[$timestamp] [$level] $message" >> "$LOG_FILE"
    fi

    # Выводим в консоль в зависимости от уровня
    case "$level" in
        ERROR)
            print_error "$message"
            ;;
        WARN)
            print_warning "$message"
            ;;
        INFO)
            if [[ $KOMUS_LOG_LEVEL -le $LOG_LEVEL_INFO ]]; then
                print_info "$message"
            fi
            ;;
        DEBUG)
            if [[ $KOMUS_LOG_LEVEL -le $LOG_LEVEL_DEBUG ]]; then
                echo -e "${C_DIM}[DEBUG] $message${C_RESET}"
            fi
            ;;
    esac
}

#------------------------------------------------------------------------------
# Вывод справки
#------------------------------------------------------------------------------
show_help() {
    print_header "$KOMUS_NAME v$KOMUS_VERSION"

    echo -e "Использование: ${C_BOLD}komus <команда> [опции]${C_RESET}"
    echo ""

    echo -e "${C_YELLOW}Команды:${C_RESET}"
    echo -e "  ${C_GREEN}up${C_RESET}             Подключиться к VPN (алиасы: connect)"
    echo -e "  ${C_GREEN}down${C_RESET}           Отключиться от VPN (алиасы: disconnect, stop)"
    echo -e "  ${C_GREEN}status${C_RESET}         Показать статус подключения (алиасы: st)"
    echo -e "  ${C_GREEN}restart${C_RESET}        Переподключиться к VPN (алиасы: reconnect)"
    echo -e "  ${C_GREEN}config${C_RESET}         Настроить параметры подключения (алиасы: setup, configure)"
    echo -e "  ${C_GREEN}password${C_RESET}       Изменить пароль (алиасы: passwd, pass)"
    echo -e "  ${C_GREEN}backup${C_RESET}         Создать резервную копию настроек"
    echo -e "  ${C_GREEN}restore${C_RESET}        Восстановить настройки из backup"
    echo -e "  ${C_GREEN}reset${C_RESET}          Сбросить все настройки"
    echo -e "  ${C_GREEN}diagnose${C_RESET}       Диагностика системы (алиасы: diag, doctor)"
    echo -e "  ${C_GREEN}monitor${C_RESET}        Мониторинг подключения"
    echo -e "  ${C_GREEN}help${C_RESET}           Показать эту справку"
    echo ""

    echo -e "${C_YELLOW}Опции:${C_RESET}"
    echo -e "  ${C_CYAN}-h, --help${C_RESET}      Показать справку"
    echo -e "  ${C_CYAN}-V, --version${C_RESET}   Показать версию"
    echo ""

    echo -e "${C_YELLOW}Примеры:${C_RESET}"
    echo -e "  ${C_DIM}# Подключиться к VPN${C_RESET}"
    echo -e "  komus up"
    echo ""
    echo -e "  ${C_DIM}# Проверить статус${C_RESET}"
    echo -e "  komus status"
    echo ""
    echo -e "  ${C_DIM}# Изменить настройки${C_RESET}"
    echo -e "  komus config"
    echo ""

    echo -e "${C_YELLOW}Файлы:${C_RESET}"
    echo -e "  ${C_DIM}~/.config/komus-vpn/config${C_RESET}        Конфигурация"
    echo -e "  ${C_DIM}~/.config/komus-vpn/.credentials${C_RESET}  Пароль"
    echo -e "  ${C_DIM}/run/user/\$UID/komus-vpn.log${C_RESET}     Лог подключения"
    echo ""
}
