# Оформление приложений Qt

[Приложения и темы](../../docs/apps.ru.md) · [Переменные окружения Niri](../niri/config.d/40-environment.kdl)

По умолчанию Ark и Okular используют стиль Darkly. За цвета отвечает Noctalia. При смене обоев шаблон `kcolorscheme` обновляет файл `~/.local/share/color-schemes/noctalia.colors`.

Установщик копирует [darklyrc](darklyrc) и [настройки Kvantum](Kvantum/kvantum.kvconfig) в `~/.config/`. Существующие файлы он сохраняет. Правки в репозитории не меняют уже созданные копии.

## Если приложение выглядит иначе

1. В терминале внутри Niri выполните `printenv QT_QPA_PLATFORMTHEME QT_STYLE_OVERRIDE`. Ожидаемые значения — `kde` и `Darkly`.
2. Проверьте пакеты командой `pacman -Q plasma-integration kde-cli-tools darkly-bin`. Если пропустили AUR, стиль Darkly мог не установиться.
3. Если оформление верное, а цвета старые, проверьте наличие `kcolorscheme` в `[theme.templates]` файла `~/.local/state/noctalia/settings.toml`. Смените обои и заново откройте приложение.

Чтобы попробовать Kvantum в одном приложении, закройте Okular и выполните `env QT_STYLE_OVERRIDE=kvantum okular`. В комплект входит настройка для темы MaterialAdw.
