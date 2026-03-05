#!/bin/bash
#==============================================================================
# test_basic.sh - Базовые тесты для Komus VPN Manager
#==============================================================================

set -o nounset
set -o pipefail

# Цвета для вывода
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly NC='\033[0m'

# Счётчики
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

#------------------------------------------------------------------------------
# Функции для тестирования
#------------------------------------------------------------------------------

test_start() {
    local name="$1"
    ((TESTS_RUN++))
    echo -e "${YELLOW}TEST:${NC} $name"
}

test_pass() {
    ((TESTS_PASSED++))
    echo -e "  ${GREEN}✓ PASS${NC}"
}

test_fail() {
    local reason="${1:-}"
    ((TESTS_FAILED++))
    echo -e "  ${RED}✗ FAIL${NC}: $reason"
}

#------------------------------------------------------------------------------
# Тесты синтаксиса
#------------------------------------------------------------------------------

test_syntax() {
    test_start "Syntax check for shell scripts"

    local scripts=(
        "lib/komus/constants.sh"
        "lib/komus/config.sh"
        "lib/komus/connection.sh"
        "lib/komus/ui.sh"
        "lib/komus/utils.sh"
        "lib/komus/wizard.sh"
        "lib/komus/komus.sh"
        "bin/komus"
    )

    local failed=0
    for script in "${scripts[@]}"; do
        if [[ -f "$script" ]]; then
            if bash -n "$script" 2>/dev/null; then
                echo "    ✓ $script"
            else
                echo "    ✗ $script"
                ((failed++))
            fi
        else
            echo "    ? $script (not found)"
        fi
    done

    if [[ $failed -eq 0 ]]; then
        test_pass
    else
        test_fail "$failed scripts have syntax errors"
    fi
}

#------------------------------------------------------------------------------
# Тесты констант
#------------------------------------------------------------------------------

test_constants() {
    test_start "Constants module"

    if [[ ! -f "lib/komus/constants.sh" ]]; then
        test_fail "constants.sh not found"
        return
    fi

    # Загружаем константы
    # shellcheck disable=SC1091
    source lib/komus/constants.sh

    local checks=0
    local passed=0

    # Проверяем основные константы
    [[ -n "$KOMUS_VERSION" ]] && ((passed++))
    ((checks++))

    [[ -n "$CONFIG_DIR" ]] && ((passed++))
    ((checks++))

    [[ -n "$EXIT_SUCCESS" ]] && ((passed++))
    ((checks++))

    [[ -n "$ICON_SUCCESS" ]] && ((passed++))
    ((checks++))

    echo "    Checks: $passed/$checks"

    if [[ $passed -eq $checks ]]; then
        test_pass
    else
        test_fail "Some constants are missing"
    fi
}

#------------------------------------------------------------------------------
# Тесты функций utils
#------------------------------------------------------------------------------

test_command_exists() {
    test_start "command_exists function"

    # shellcheck disable=SC1091
    source lib/komus/utils.sh

    if command_exists bash; then
        echo "    ✓ bash exists"
    else
        test_fail "bash should exist"
        return
    fi

    if ! command_exists nonexistent_command_12345; then
        echo "    ✓ nonexistent command does not exist"
    else
        test_fail "nonexistent command should not exist"
        return
    fi

    test_pass
}

test_validate_host() {
    test_start "validate_host function"

    # shellcheck disable=SC1091
    source lib/komus/constants.sh
    # shellcheck disable=SC1091
    source lib/komus/config.sh

    local passed=0
    local total=0

    # Валидные хосты
    local -a valid_hosts=("vpn.example.com" "vpn-gw-2.komus.net" "192.168.1.1" "localhost")
    for host in "${valid_hosts[@]}"; do
        ((total++))
        if validate_host "$host"; then
            echo "    ✓ '$host' is valid"
            ((passed++))
        else
            echo "    ✗ '$host' should be valid"
        fi
    done

    # Невалидные хосты
    local -a invalid_hosts=("" "invalid host" "-invalid")
    for host in "${invalid_hosts[@]}"; do
        ((total++))
        if ! validate_host "$host"; then
            echo "    ✓ '$host' is invalid (as expected)"
            ((passed++))
        else
            echo "    ✗ '$host' should be invalid"
        fi
    done

    echo "    Checks: $passed/$total"

    if [[ $passed -eq $total ]]; then
        test_pass
    else
        test_fail "Some validations failed"
    fi
}

test_validate_username() {
    test_start "validate_username function"

    # shellcheck disable=SC1091
    source lib/komus/constants.sh
    # shellcheck disable=SC1091
    source lib/komus/config.sh

    local passed=0
    local total=0

    # Валидные имена
    local -a valid_users=("user" "user_name" "user.name" "user-name" "User123")
    for user in "${valid_users[@]}"; do
        ((total++))
        if validate_username "$user"; then
            echo "    ✓ '$user' is valid"
            ((passed++))
        else
            echo "    ✗ '$user' should be valid"
        fi
    done

    # Невалидные имена
    local -a invalid_users=("" "user name" "user@name")
    for user in "${invalid_users[@]}"; do
        ((total++))
        if ! validate_username "$user"; then
            echo "    ✓ '$user' is invalid (as expected)"
            ((passed++))
        else
            echo "    ✗ '$user' should be invalid"
        fi
    done

    echo "    Checks: $passed/$total"

    if [[ $passed -eq $total ]]; then
        test_pass
    else
        test_fail "Some validations failed"
    fi
}

test_format_duration() {
    test_start "format_duration function"

    # shellcheck disable=SC1091
    source lib/komus/utils.sh

    local passed=0
    local total=0

    # Тесты
    local result
    result=$(format_duration 0)
    ((total++))
    if [[ "$result" == "0s" ]]; then
        echo "    ✓ 0s -> $result"
        ((passed++))
    else
        echo "    ✗ 0s -> expected '0s', got '$result'"
    fi

    result=$(format_duration 65)
    ((total++))
    if [[ "$result" == "1m 5s" ]]; then
        echo "    ✓ 65s -> $result"
        ((passed++))
    else
        echo "    ✗ 65s -> expected '1m 5s', got '$result'"
    fi

    result=$(format_duration 3661)
    ((total++))
    if [[ "$result" == "1h 1m 1s" ]]; then
        echo "    ✓ 3661s -> $result"
        ((passed++))
    else
        echo "    ✗ 3661s -> expected '1h 1m 1s', got '$result'"
    fi

    echo "    Checks: $passed/$total"

    if [[ $passed -eq $total ]]; then
        test_pass
    else
        test_fail "Some format tests failed"
    fi
}

#------------------------------------------------------------------------------
# Тесты UI
#------------------------------------------------------------------------------

test_ui_functions() {
    test_start "UI functions"

    # shellcheck disable=SC1091
    source lib/komus/constants.sh
    # shellcheck disable=SC1091
    source lib/komus/ui.sh

    local -a functions=("print_success" "print_error" "print_warning" "print_info" "print_header")
    local passed=0

    for func in "${functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "    ✓ $func defined"
            ((passed++))
        else
            echo "    ✗ $func not defined"
        fi
    done

    if [[ $passed -eq ${#functions[@]} ]]; then
        test_pass
    else
        test_fail "Some UI functions missing"
    fi
}

test_supports_color() {
    test_start "supports_color function"

    # shellcheck disable=SC1091
    source lib/komus/constants.sh
    # shellcheck disable=SC1091
    source lib/komus/ui.sh

    # Тест с отключенными цветами
    KOMUS_NO_COLOR=1
    if ! supports_color; then
        echo "    ✓ Color disabled when KOMUS_NO_COLOR=1"
        test_pass
    else
        test_fail "Color should be disabled"
    fi
}

#------------------------------------------------------------------------------
# Тесты config
#------------------------------------------------------------------------------

test_config_functions() {
    test_start "Config functions"

    # shellcheck disable=SC1091
    source lib/komus/constants.sh
    # shellcheck disable=SC1091
    source lib/komus/config.sh

    local -a functions=("is_configured" "load_config" "save_config" "validate_host" "validate_username")
    local passed=0

    for func in "${functions[@]}"; do
        if declare -f "$func" >/dev/null; then
            echo "    ✓ $func defined"
            ((passed++))
        else
            echo "    ✗ $func not defined"
        fi
    done

    if [[ $passed -eq ${#functions[@]} ]]; then
        test_pass
    else
        test_fail "Some config functions missing"
    fi
}

#------------------------------------------------------------------------------
# Тесты expect скрипта
#------------------------------------------------------------------------------

test_expect_script() {
    test_start "Expect script syntax"

    if [[ -f "lib/komus/komus-connect.exp" ]]; then
        # Проверяем наличие ключевых команд
        if grep -q "spawn" lib/komus/komus-connect.exp && \
           grep -q "expect" lib/komus/komus-connect.exp && \
           grep -q "validate_env" lib/komus/komus-connect.exp; then
            test_pass
        else
            test_fail "Missing expect commands"
        fi
    else
        test_fail "komus-connect.exp not found"
    fi
}

#------------------------------------------------------------------------------
# Тесты version_compare
#------------------------------------------------------------------------------

test_version_compare() {
    test_start "version_compare function"

    # shellcheck disable=SC1091
    source lib/komus/utils.sh

    local passed=0
    local total=0

    local result
    result=$(version_compare "1.0.0" "2.0.0")
    ((total++))
    if [[ "$result" == "-1" ]]; then
        echo "    ✓ 1.0.0 < 2.0.0"
        ((passed++))
    else
        echo "    ✗ Expected -1, got '$result'"
    fi

    result=$(version_compare "2.0.0" "1.0.0")
    ((total++))
    if [[ "$result" == "1" ]]; then
        echo "    ✓ 2.0.0 > 1.0.0"
        ((passed++))
    else
        echo "    ✗ Expected 1, got '$result'"
    fi

    result=$(version_compare "1.0.0" "1.0.0")
    ((total++))
    if [[ "$result" == "0" ]]; then
        echo "    ✓ 1.0.0 == 1.0.0"
        ((passed++))
    else
        echo "    ✗ Expected 0, got '$result'"
    fi

    echo "    Checks: $passed/$total"

    if [[ $passed -eq $total ]]; then
        test_pass
    else
        test_fail "Some version compare tests failed"
    fi
}

#------------------------------------------------------------------------------
# Запуск тестов
#------------------------------------------------------------------------------

run_tests() {
    echo ""
    echo "========================================"
    echo "  Komus VPN Manager - Test Suite"
    echo "========================================"
    echo ""

    # Переходим в директорию проекта
    cd "$(dirname "$0")/.." || exit 1

    # Запускаем тесты
    test_syntax
    test_constants
    test_command_exists
    test_validate_host
    test_validate_username
    test_format_duration
    test_ui_functions
    test_supports_color
    test_config_functions
    test_expect_script
    test_version_compare

    # Итоги
    echo ""
    echo "========================================"
    echo "  Results"
    echo "========================================"
    echo ""
    echo "  Tests run:    $TESTS_RUN"
    echo -e "  ${GREEN}Passed:${NC}       $TESTS_PASSED"
    echo -e "  ${RED}Failed:${NC}       $TESTS_FAILED"
    echo ""

    if [[ $TESTS_FAILED -eq 0 ]]; then
        echo -e "${GREEN}All tests passed!${NC}"
        exit 0
    else
        echo -e "${RED}Some tests failed!${NC}"
        exit 1
    fi
}

run_tests "$@"
