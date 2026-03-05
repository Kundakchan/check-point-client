# Systemd интеграция для Komus VPN Manager

Этот каталог содержит файлы для интеграции с systemd.

## Автозапуск VPN при входе в систему

### Установка

```bash
# Копируем service файл
mkdir -p ~/.config/systemd/user/
cp komus-vpn.service ~/.config/systemd/user/

# Перезагружаем конфигурацию systemd
systemctl --user daemon-reload

# Включаем автозапуск
systemctl --user enable komus-vpn.service

# Запускаем
systemctl --user start komus-vpn.service
```

### Управление сервисом

```bash
# Проверить статус
systemctl --user status komus-vpn.service

# Остановить
systemctl --user stop komus-vpn.service

# Перезапустить
systemctl --user restart komus-vpn.service

# Отключить автозапуск
systemctl --user disable komus-vpn.service
```

### Просмотр логов

```bash
# Логи сервиса
journalctl --user -u komus-vpn.service -f

# Логи за последний час
journalctl --user -u komus-vpn.service --since "1 hour ago"
```
