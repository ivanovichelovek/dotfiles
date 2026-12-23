# Плагины Noctalia

[Рабочий стол](../../../docs/desktop.ru.md) · [Настройки оболочки](../settings.toml)

| Плагин | Как проверить |
|---|---|
| [equals-calc](equals-calc/) | Нажмите `Super+Space` и введите `=2+2`. В меню появится результат |
| [run-command](run-command/) | Введите команду, например `htop`, если она установлена. Для подсказок используйте `/sh` |
| [focused-app](focused-app/) | Переключитесь между окнами. Виджет на панели показывает активное приложение |

## Если в меню нет калькулятора или команд

Проверьте раздел `[plugins]` в `~/.local/state/noctalia/settings.toml`. Источник `niri-config` должен указывать на каталог плагинов. Имя источника осталось прежним после переименования репозитория.

Если источника ещё нет, добавьте его из сеанса Noctalia.

```bash
noctalia msg plugins source add niri-config path ~/dotfiles/dots/noctalia/plugins
```

Включите нужные плагины по идентификаторам из их файлов `plugin.toml`.

```bash
noctalia msg plugins enable ivanovichelovek/run-command
noctalia msg plugins enable ivanovichelovek/equals-calc
```

## Если на панели пусто

Виджет [focused-app](focused-app/) получает данные от [фонового скрипта](../../../bin/focused-app-watch). Проверьте его службу и журнал оболочки.

```bash
systemctl --user status focused-app-watch.service
tail -n 40 ~/.cache/noctalia/noctalia.log
```

Для проверки манифеста после правок выполните `noctalia plugins lint ~/dotfiles/dots/noctalia/plugins/run-command`, подставив каталог своего плагина.
