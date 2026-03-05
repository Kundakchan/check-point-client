#!/bin/bash
#==============================================================================
# wizard.sh - Мастер настройки Komus VPN Manager
#==============================================================================
# Интерактивная настройка VPN подключения: первичная конфигурация,
# изменение параметров и управление настройками.
#==============================================================================

set -o nounset

# Guard: предотвращаем повторную загрузку
if [[ -n "${KOMUS_WIZARD_LOADED:-}" ]]; then
    return 0
fi
readonly KOMUS_WIZARD_LOADED=1

# Подключаем зависимости
: "${LIB_DIR:=/usr/lib/komus}"
source "$LIB_DIR/constants.sh"
source "$LIB_DIR/config.sh"
source "$LIB_DIR/ui.sh"
source "$LIB_DIR/utils.sh"

#------------------------------------------------------------------------------
# Основной мастер настройки
#------------------------------------------------------------------------------
setup_wizard() {
    print_header "$KOMUS_NAME - Настройка"

    echo -e "${C_YELLOW}Это первый запуск. Необходимо настроить подключение.${C_RESET}"
    echo ""

    # Создаём директорию конфигурации
    mkdir -p "$CONFIG_DIR" || return "$EXIT_RUNTIME_ERROR"
    chmod "$DIR_MODE" "$CONFIG_DIR" || return "$EXIT_RUNTIME_ERROR"

    # Шаг 1: Ввод хоста
    VPN_HOST=$(input_host)

    # Шаг 2: Ввод логина
    VPN_USER=$(input_username)

    # Метод аутентификации всегда 1 (Username Password)
    AUTH_METHOD="1"

    # Шаг 3: Ввод пароля
    print_info "Настройка пароля VPN"
    local password
    password=$(prompt_password "Введите пароль VPN")

    # Сохраняем конфигурацию
    CONFIG_VERSION="2"
    save_config || return "$EXIT_RUNTIME_ERROR"
    save_password "$password" || return "$EXIT_RUNTIME_ERROR"

    # Показываем результат
    echo ""
    print_success "Настройка завершена!"
    echo ""

    print_info_block "Параметры подключения" \
        "Хост:     $VPN_HOST" \
        "Логин:    $VPN_USER" \
        "Метод:    $(get_auth_method_name "$AUTH_METHOD")" \
        "Пароль:   ********"

    print_info "Конфигурация сохранена в: $CONFIG_FILE"
    print_info "Пароль сохранен в: $CREDENTIALS_FILE"
    echo ""
}

#------------------------------------------------------------------------------
# Ввод хоста с валидацией
#------------------------------------------------------------------------------
input_host() {
    local host

    while true; do
        echo -e "${C_CYAN}→ VPN сервер (хост)${C_RESET}" >&2
        read -r -p "   Введите значение: " host >&2
        if validate_host "$host"; then
            printf '%s\n' "$host"
            return 0
        fi
        print_error "Некорректный формат хоста"
        echo "" >&2
    done
}

#------------------------------------------------------------------------------
# Ввод логина с валидацией
#------------------------------------------------------------------------------
input_username() {
    local user

    while true; do
        echo -e "${C_CYAN}→ Логин (username)${C_RESET}" >&2
        read -r -p "   Введите значение: " user >&2
        if validate_username "$user"; then
            printf '%s\n' "$user"
            return 0
        fi
        print_error "Логин может содержать только буквы, цифры, _, . и -"
        echo "" >&2
    done
}

#------------------------------------------------------------------------------
# Меню изменения настроек
#------------------------------------------------------------------------------
config_menu() {
    print_header "Настройка $KOMUS_NAME"

    # Загружаем текущие значения
    load_config || true

    # Показываем текущие настройки
    if is_configured; then
        print_subheader "Текущие настройки"
        print_status "Хост" "${VPN_HOST:-не задан}"
        print_status "Логин" "${VPN_USER:-не задан}"
        print_status "Метод" "Username Password"
        echo ""

        # Меню выбора
        local choice
        show_menu "Что вы хотите изменить?" \
            "Изменить хост (сервер)" \
            "Изменить логин (пользователь)" \
            "Изменить пароль" \
            "Полная перенастройка" \
            "Отмена"
        read -r -p "Выбор [1-4]: " choice
        echo ""

        case "$choice" in
            1) config_change_host ;;
            2) config_change_user ;;
            3) config_change_password ;;
            4)
                reset_config
                setup_wizard
                ;;
            *)
                print_info "Отменено"
                return 0
                ;;
        esac
    else
        # Если конфигурации нет, запускаем полный мастер
        setup_wizard
    fi
}

#------------------------------------------------------------------------------
# Изменение хоста
#------------------------------------------------------------------------------
config_change_host() {
    print_subheader "Изменение хоста"
    print_status "Текущий" "${VPN_HOST:-не задан}"
    echo ""

    local new_host
    new_host=$(input_host)

    VPN_HOST="$new_host"
    save_config || return "$EXIT_RUNTIME_ERROR"
    print_success "Хост обновлён: $VPN_HOST"
}

#------------------------------------------------------------------------------
# Изменение логина
#------------------------------------------------------------------------------
config_change_user() {
    print_subheader "Изменение логина"
    print_status "Текущий" "${VPN_USER:-не задан}"
    echo ""

    local new_user
    new_user=$(input_username)

    VPN_USER="$new_user"
    save_config || return "$EXIT_RUNTIME_ERROR"
    print_success "Логин обновлён: $VPN_USER"
}

#------------------------------------------------------------------------------
# Изменение пароля
#------------------------------------------------------------------------------
config_change_password() {
    print_subheader "Изменение пароля"

    local password
    password=$(prompt_password "Новый пароль VPN")

    save_password "$password" || return "$EXIT_RUNTIME_ERROR"
    print_success "Пароль обновлён"
}

#------------------------------------------------------------------------------
# Быстрая смена пароля
#------------------------------------------------------------------------------
config_password_quick() {
    load_config || return "$EXIT_CONFIG_ERROR"
    config_change_password
}

#------------------------------------------------------------------------------
# Сброс настроек с подтверждением
#------------------------------------------------------------------------------
config_reset() {
    print_header "Сброс настроек"

    print_warning "Это действие удалит все настройки и пароль!"
    echo ""

    if confirm "Вы уверены, что хотите сбросить все настройки?"; then
        reset_config
        print_success "Настройки сброшены"
        print_info "Запустите 'komus up' для новой настройки"
    else
        print_info "Отменено"
    fi
}

#------------------------------------------------------------------------------
# Резервное копирование настроек
#------------------------------------------------------------------------------
config_backup() {
    print_header "Резервное копирование настроек"

    if ! is_configured; then
        print_error "Нет настроек для резервного копирования"
        return "$EXIT_CONFIG_ERROR"
    fi

    local backup_file="${1:-komus-vpn-backup-$(date +%Y%m%d_%H%M%S).tar.gz}"

    if export_config "$backup_file"; then
        print_success "Резервная копия создана: $backup_file"
    else
        print_error "Ошибка создания резервной копии"
        return "$EXIT_GENERAL_ERROR"
    fi
}

#------------------------------------------------------------------------------
# Восстановление настроек
#------------------------------------------------------------------------------
config_restore() {
    print_header "Восстановление настроек"

    local backup_file="${1:-}"

    if [[ -z "$backup_file" ]]; then
        print_error "Укажите файл резервной копии"
        print_info "Использование: komus restore <файл.tar.gz>"
        return "$EXIT_CONFIG_ERROR"
    fi

    if [[ ! -f "$backup_file" ]]; then
        print_error "Файл не найден: $backup_file"
        return "$EXIT_CONFIG_ERROR"
    fi

    if confirm "Восстановить настройки из $backup_file?"; then
        if import_config "$backup_file"; then
            print_success "Настройки восстановлены"
            load_config || true
            print_status "Хост" "${VPN_HOST:-не задан}"
            print_status "Логин" "${VPN_USER:-не задан}"
        else
            print_error "Ошибка восстановления настроек"
            return "$EXIT_GENERAL_ERROR"
        fi
    else
        print_info "Отменено"
    fi
}

#------------------------------------------------------------------------------
# Показать текущую конфигурацию
#------------------------------------------------------------------------------
config_show() {
    load_config || return "$EXIT_CONFIG_ERROR"

    print_header "Текущая конфигурация"

    print_info_block "Настройки VPN" \
        "Хост:           ${VPN_HOST:-не задан}" \
        "Логин:          ${VPN_USER:-не задан}" \
        "Метод:          $(get_auth_method_name "${AUTH_METHOD:-1}")" \
        "Версия конфига: ${CONFIG_VERSION:-1}"

    if [[ -f "$CREDENTIALS_FILE" ]]; then
        print_status "Пароль" "Настроен" "success"
    else
        print_status "Пароль" "Не настроен" "warning"
    fi

    echo ""

    print_subheader "Файлы конфигурации"
    print_status "Директория" "$CONFIG_DIR"
    print_status "Конфиг" "$CONFIG_FILE"
    print_status "Пароль" "$CREDENTIALS_FILE"
    print_status "Runtime" "$RUN_DIR"

    echo ""
}
