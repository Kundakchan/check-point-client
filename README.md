# Komus VPN Manager v3.0

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Bash](https://img.shields.io/badge/Bash-4.0%2B-green.svg)](https://www.gnu.org/software/bash/)
[![Platform](https://img.shields.io/badge/Platform-Linux-blue.svg)](https://www.linux.org/)

**Komus VPN Manager** — это профессиональный CLI-инструмент для автоматизации подключения к VPN серверам Check Point. Предоставляет простой и интуитивно понятный интерфейс для управления VPN-соединениями.

## Особенности

- **Модульная архитектура** — чистый, поддерживаемый код с разделением ответственности
- **Безопасное хранение учётных данных** — правильные права доступа к файлам конфигурации
- **Интерактивный мастер настройки** — удобная первичная конфигурация
- **Автоматическая проверка аутентификации** — детектирование ошибок подключения
- **Мониторинг и диагностика** — отслеживание состояния подключения
- **Резервное копирование** — экспорт/импорт настроек
- **Bash completion** — автодополнение команд и опций
- **Цветной вывод** — наглядное представление информации
- **Подробное логирование** — диагностика проблем

## Требования

- Linux (Ubuntu, Debian или совместимый дистрибутив)
- Bash 4.0 или выше
- Expect 5.45 или выше
- Check Point VPN клиент (`cp_client`)

## Установка

### Из deb-пакета (рекомендуется)

```bash
# Скачайте и установите пакет
sudo dpkg -i komus-vpn_3.0.0_all.deb

# Если нужны зависимости
sudo apt install -f

# Активация автодополнения
source /etc/bash_completion.d/komus
```

### Из исходников

```bash
# Клонирование репозитория
git clone https://github.com/Kundakchan/check-point-client.git
cd check-point-client

# Установка зависимостей
make deps

# Сборка и установка
sudo make install

# Или сборка deb-пакета
make build
sudo dpkg -i komus-vpn_3.0.0_all.deb
```

### Ручная установка

```bash
# Копирование файлов
sudo cp -r lib/komus /usr/lib/
sudo cp bin/komus /usr/bin/
sudo cp etc/bash_completion.d/komus /etc/bash_completion.d/

# Установка прав
sudo chmod 755 /usr/bin/komus
sudo chmod 755 /usr/lib/komus/komus-connect.exp
sudo chmod 644 /usr/lib/komus/*.sh
```

## Использование

### Первый запуск

```bash
komus up
```

При первом запуске появится интерактивный мастер настройки:

```
╔════════════════════════════════════════════════════════════╗
║        Komus VPN Manager v3.0 - Настройка                  ║
╚════════════════════════════════════════════════════════════╝

Это первый запуск. Необходимо настроить подключение.

→ VPN сервер (хост)
   Введите адрес VPN сервера:

→ Логин (username)
   Введите ваш логин:

→ Введите пароль VPN
   Пароль: ********
   Подтверждение: ********

✅ Настройка завершена!
```

### Основные команды

| Команда | Описание | Алиасы |
|---------|----------|--------|
| `komus up` | Подключиться к VPN | `connect` |
| `komus down` | Отключиться от VPN | `disconnect`, `stop` |
| `komus status` | Показать статус подключения | `st` |
| `komus restart` | Переподключиться | `reconnect` |
| `komus config` | Открыть меню настройки | `setup`, `configure` |
| `komus password` | Изменить пароль | `passwd`, `pass` |
| `komus diagnose` | Диагностика системы | `diag`, `doctor` |
| `komus backup <file>` | Создать резервную копию | — |
| `komus restore <file>` | Восстановить настройки | — |
| `komus reset` | Сбросить все настройки | — |
| `komus monitor [sec]` | Мониторинг подключения | — |
| `komus help` | Показать справку | — |

### Опции командной строки

| Опция | Описание |
|-------|----------|
| `-h, --help` | Показать справку |
| `-V, --version` | Показать версию |

### Примеры

```bash
# Подключиться к VPN (при первом запуске спросит настройки)
komus up

# Проверить статус
komus status

# Диагностика проблем
komus diagnose

# Создание резервной копии
komus backup ~/vpn-backup.tar.gz

# Восстановление из резервной копии
komus restore ~/vpn-backup.tar.gz

# Мониторинг подключения (обновление каждые 5 секунд)
komus monitor 5

# Изменить настройки
komus config

# Сбросить настройки и настроить заново
komus reset
```

## Структура проекта

```
check-point-client/
├── bin/
│   └── komus                 # Точка входа (CLI wrapper)
├── lib/
│   └── komus/
│       ├── komus.sh          # Главный скрипт (CLI)
│       ├── constants.sh      # Глобальные константы
│       ├── config.sh         # Управление конфигурацией
│       ├── connection.sh     # Управление подключением
│       ├── ui.sh             # Пользовательский интерфейс
│       ├── utils.sh          # Утилиты
│       ├── wizard.sh         # Мастер настройки
│       └── komus-connect.exp # Expect скрипт
├── etc/
│   └── bash_completion.d/
│       └── komus             # Bash completion
├── DEBIAN/
│   ├── control               # Метаданные пакета
│   ├── postinst              # Скрипт после установки
│   ├── prerm                 # Скрипт перед удалением
│   └── postrm                # Скрипт после удаления
├── tests/                    # Тесты
├── Makefile                  # Сборка и установка
├── README.md                 # Документация
└── CHANGELOG.md              # История изменений
```

## Файлы конфигурации

| Файл | Описание | Права |
|------|----------|-------|
| `~/.config/komus-vpn/config` | Основная конфигурация | 600 |
| `~/.config/komus-vpn/.credentials` | Пароль | 600 |
| `/run/user/$UID/komus-vpn/komus-vpn.log` | Лог подключения | 600 |
| `/run/user/$UID/komus-vpn/komus-vpn.pid` | PID процесса | 600 |

## Безопасность

- ✅ Пароли хранятся с правами 600 (только владелец)
- ✅ Директория конфигурации имеет права 700
- ✅ Runtime файлы в `/run/user/$UID/` (доступны только владельцу)
- ✅ Проверка аутентификации с детектированием ошибок
- ✅ Поддержка шифрования паролей через OpenSSL (опционально)

## Разработка

### Сборка

```bash
# Проверка синтаксиса
make test

# Линтинг (требуется shellcheck)
make lint

# Сборка deb-пакета
make build

# Создание архива
make package
```

### Тестирование

```bash
# Запуск тестов
make test

# Проверка установки
make check
```

### Зависимости для разработки

```bash
make deps
```

Установит: expect, fakeroot, dpkg-dev, shellcheck

## Устранение неполадок

### Ошибка: expect не установлен

```bash
sudo apt install expect
```

### Ошибка: cp_client не найден

Установите Check Point VPN клиент согласно инструкции вашего администратора.

### Ошибка аутентификации

```bash
# Проверьте настройки
komus config

# Измените пароль
komus password
```

### VPN не подключается

```bash
# Диагностика
komus diagnose

# Проверка лога
cat /run/user/$UID/komus-vpn/komus-vpn.log

# Переподключение
komus restart
```

### Начать заново

```bash
# Сброс всех настроек
komus reset

# Или вручную
rm -rf ~/.config/komus-vpn
komus up
```

## Удаление

### Полное удаление

```bash
# Удалить пакет
sudo dpkg -r komus-vpn

# Удалить пакет с настройками
sudo dpkg -P komus-vpn

# Удалить пользовательские настройки (опционально)
rm -rf ~/.config/komus-vpn

# Удалить runtime файлы (опционально)
rm -rf /run/user/$UID/komus-vpn
```

### Быстрое удаление

```bash
# Одна команда для полного удаления
sudo dpkg -P komus-vpn && rm -rf ~/.config/komus-vpn
```

### Проверка удаления

```bash
# Проверить, что пакет удалён
dpkg -l | grep komus-vpn  # Не должно вывести ничего

# Проверить, что файлы удалены
ls /usr/bin/komus         # Не должно существовать
ls /usr/lib/komus         # Не должно существовать
```

## Лицензия

MIT License. См. файл [LICENSE](LICENSE).

## Автор

Kundakchan

## Ссылки

- [Репозиторий GitHub](https://github.com/Kundakchan/check-point-client)
- [Сообщить о проблеме](https://github.com/Kundakchan/check-point-client/issues)
