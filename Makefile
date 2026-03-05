#==============================================================================
# Makefile для Komus VPN Manager
#==============================================================================
# Использование:
#   make              - Показать справку
#   make build        - Собрать deb-пакет
#   make install      - Установить локально
#   make uninstall    - Удалить
#   make clean        - Очистить временные файлы
#   make test         - Запустить тесты
#   make lint         - Проверить код
#==============================================================================

.PHONY: all build install uninstall clean test lint help

# Переменные
PACKAGE_NAME := komus-vpn
VERSION := 3.0.0
ARCH := all
DEB_FILE := $(PACKAGE_NAME)_$(VERSION)_$(ARCH).deb

# Директории
PREFIX ?= /usr
DESTDIR ?=
LIB_DIR := $(PREFIX)/lib/komus
BIN_DIR := $(PREFIX)/bin
COMP_DIR := /etc/bash_completion.d

# Исходные файлы
LIB_FILES := $(wildcard lib/komus/*.sh lib/komus/*.exp)
BIN_FILES := bin/komus
COMP_FILES := etc/bash_completion.d/komus

# Поиск файлов для установки
ifeq ($(PREFIX),/usr)
    COMP_DEST := /etc/bash_completion.d
else
    COMP_DEST := $(PREFIX)/share/bash-completion/completions
endif

#------------------------------------------------------------------------------
# Основные цели
#------------------------------------------------------------------------------

all: help

help:
	@echo ""
	@echo "Komus VPN Manager v$(VERSION) - Makefile"
	@echo ""
	@echo "Использование:"
	@echo "  make build        Собрать deb-пакет"
	@echo "  make install      Установить локально (требует root)"
	@echo "  make uninstall    Удалить установленные файлы"
	@echo "  make clean        Очистить временные файлы"
	@echo "  make test         Запустить тесты"
	@echo "  make lint         Проверить код (shellcheck)"
	@echo "  make package      Создать tar.gz архив"
	@echo "  make help         Показать эту справку"
	@echo ""
	@echo "Переменные:"
	@echo "  PREFIX=$(PREFIX)"
	@echo "  DESTDIR=$(DESTDIR)"
	@echo ""

#------------------------------------------------------------------------------
# Сборка deb-пакета
#------------------------------------------------------------------------------

build: check-deb
	@echo "Сборка deb-пакета $(DEB_FILE)..."
	@chmod 755 DEBIAN/postinst DEBIAN/prerm DEBIAN/postrm
	@chmod 755 bin/komus
	@chmod 755 lib/komus/komus-connect.exp
	@chmod 644 lib/komus/*.sh
	@chmod 644 etc/bash_completion.d/komus
	@fakeroot dpkg-deb --build . $(DEB_FILE)
	@echo ""
	@echo "✅ Пакет собран: $(DEB_FILE)"
	@echo ""
	@dpkg-deb --info $(DEB_FILE)

check-deb:
	@command -v dpkg-deb >/dev/null || { echo "Ошибка: dpkg-deb не найден" >&2; exit 1; }
	@command -v fakeroot >/dev/null || echo "Внимание: fakeroot не установлен, используем прямой запуск"

#------------------------------------------------------------------------------
# Установка
#------------------------------------------------------------------------------

install: install-lib install-bin install-comp
	@echo ""
	@echo "✅ Установка завершена"
	@echo ""
	@echo "Запустите 'source $(COMP_DEST)/komus' для активации автодополнения"
	@echo ""

install-lib:
	@echo "Установка библиотек в $(DESTDIR)$(LIB_DIR)/..."
	@install -d -m 755 $(DESTDIR)$(LIB_DIR)
	@install -m 644 lib/komus/*.sh $(DESTDIR)$(LIB_DIR)/
	@install -m 755 lib/komus/komus-connect.exp $(DESTDIR)$(LIB_DIR)/

install-bin:
	@echo "Установка исполняемого файла в $(DESTDIR)$(BIN_DIR)/..."
	@install -d -m 755 $(DESTDIR)$(BIN_DIR)
	@install -m 755 bin/komus $(DESTDIR)$(BIN_DIR)/

install-comp:
	@echo "Установка bash completion в $(DESTDIR)$(COMP_DEST)/..."
	@install -d -m 755 $(DESTDIR)$(COMP_DEST)
	@install -m 644 etc/bash_completion.d/komus $(DESTDIR)$(COMP_DEST)/

#------------------------------------------------------------------------------
# Удаление
#------------------------------------------------------------------------------

uninstall:
	@echo "Удаление файлов..."
	@rm -f $(DESTDIR)$(BIN_DIR)/komus
	@rm -rf $(DESTDIR)$(LIB_DIR)
	@rm -f $(DESTDIR)$(COMP_DEST)/komus
	@echo "✅ Удаление завершено"

#------------------------------------------------------------------------------
# Очистка
#------------------------------------------------------------------------------

clean:
	@echo "Очистка временных файлов..."
	@rm -f *.deb
	@rm -f *.tar.gz
	@rm -rf tmp/
	@find . -name "*.log" -delete
	@find . -name "*~" -delete
	@echo "✅ Очистка завершена"

#------------------------------------------------------------------------------
# Тестирование
#------------------------------------------------------------------------------

test: test-syntax test-unit
	@echo ""
	@echo "✅ Все тесты пройдены"

test-syntax:
	@echo "Проверка синтаксиса bash скриптов..."
	@for f in lib/komus/*.sh bin/komus; do \
		bash -n "$$f" || exit 1; \
		echo "  ✓ $$f"; \
	done

test-unit:
	@echo "Запуск unit тестов..."
	@if [ -d tests ]; then \
		for t in tests/test_*.sh; do \
			echo "  Запуск $$t..."; \
			bash "$$t" || exit 1; \
		done; \
	else \
		echo "  Тесты не найдены"; \
	fi

#------------------------------------------------------------------------------
# Линтинг
#------------------------------------------------------------------------------

lint:
	@echo "Проверка кода shellcheck..."
	@if command -v shellcheck >/dev/null; then \
		for f in lib/komus/*.sh bin/komus DEBIAN/post* DEBIAN/pre*; do \
			echo "  Проверка $$f..."; \
			shellcheck -s bash "$$f" || true; \
		done; \
	else \
		echo "shellcheck не установлен. Установите: apt install shellcheck"; \
	fi

#------------------------------------------------------------------------------
# Архивирование
#------------------------------------------------------------------------------

package:
	@echo "Создание архива $(PACKAGE_NAME)-$(VERSION).tar.gz..."
	@tar --exclude='.git' \
	     --exclude='*.deb' \
	     --exclude='*.tar.gz' \
	     --exclude='tmp' \
	     --exclude='*.log' \
	     -czvf $(PACKAGE_NAME)-$(VERSION).tar.gz \
	     --transform "s,^\.,$(PACKAGE_NAME)-$(VERSION)," .
	@echo "✅ Архив создан: $(PACKAGE_NAME)-$(VERSION).tar.gz"

#------------------------------------------------------------------------------
# Дополнительные цели
#------------------------------------------------------------------------------

# Установка зависимостей
deps:
	@echo "Установка зависимостей..."
	sudo apt update
	sudo apt install -y expect fakeroot dpkg-dev shellcheck
	@echo "✅ Зависимости установлены"

# Показать размер
size:
	@echo "Размер файлов:"
	@du -sh lib/komus/
	@du -sh bin/
	@echo ""
	@echo "Общий размер:"
	@du -sh .

# Проверка установки
check:
	@echo "Проверка установки..."
	@command -v komus && echo "✅ komus установлен" || echo "❌ komus не установлен"
	@[ -d "$(LIB_DIR)" ] && echo "✅ библиотека установлена" || echo "❌ библиотека не установлена"
	@[ -f "$(COMP_DEST)/komus" ] && echo "✅ bash completion установлен" || echo "❌ bash completion не установлен"
