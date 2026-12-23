# Что устанавливает bootstrap.sh

[На главную](../README.ru.md) · [Параметры установки](install.ru.md) · [Обновление](updates.ru.md)

При обычной установке вы получаете Niri с панелью Noctalia, терминал Ghostty, файловый менеджер Yazi, редактор Zed и браузер Zen. Программы для отдельных задач можно пропустить на соответствующем шаге.

## Откуда берутся программы

| Программа | Источник и способ установки |
|---|---|
| Niri | Пакет `niri` из Arch |
| Noctalia | [noctalia-git из AUR](https://aur.archlinux.org/packages/noctalia-git). При сборке берётся ветка `main` [проекта на GitHub](https://github.com/noctalia-dev/noctalia) |
| Экран входа | `greetd` и `noctalia-greeter` из Arch. Можно выбрать другой вариант или оставить свой |
| AyuGram Glass | [Сборка с патчами прозрачности](../pkgs/ayugram-glass/README.md) |
| Yandex Music | [Релиз SpolzerMod/yamusic-rs](https://github.com/SpolzerMod/yamusic-rs), упакованный в [пакет Arch](../pkgs/yamusic-rs/PKGBUILD) |
| Zen | [Официальный архив](https://github.com/zen-browser/desktop/releases), установка в `/opt/zen` |
| RandomWallpaper | [GitHub](https://github.com/ivanovichelovek/RandomWallpaper) через uv при настройке Niri. Установленный через pacman пакет сохраняется |
| Darkly, Happ, TG WS Proxy и StayFree | AUR, пакеты `darkly-bin`, `happ-desktop-bin`, `tg-ws-proxy-bin` и `stayfree-desktop`. При отсутствии yay установщик сначала ставит `yay-bin` |

## Основной список Arch

Пакеты в таблице устанавливаются одним шагом. Зависимости сборки смотрите в рецептах по ссылкам выше. Актуальные списки хранятся в [install/packages](../install/packages). Команда `./dotfiles packages` покажет базовые группы с учётом локальных изменений.

| Группа | Пакеты |
|---|---|
| Приложения | `thunderbird`, `qbittorrent`, `steam` при включённом multilib |
| Загрузка и разработка | `git-delta`, `yt-dlp`, `chafa`, `deno`, `w3m`, `zathura`, `zathura-pdf-mupdf`, `gtest` |
| Службы и утилиты | `syncthing`, `cups`, `swayidle`, `zenity`, `libnotify`, `xorg-xprop`, `pacman-contrib` |
| Графика и рабочий стол | `mesa`, `alsa-ucm-conf`, `power-profiles-daemon`, `niri`, `xdg-desktop-portal-gtk`, `xdg-desktop-portal-gnome`, `polkit-gnome`, `xdg-user-dirs`, `qt6-wayland`, `xorg-xwayland`, `xwayland-satellite`, `xcb-util-cursor` |
| Терминал и редакторы | `fish`, `ghostty`, `zed`, `starship`, `eza` |
| Документы и разработка | `ripgrep`, `clang`, `typst`, `tinymist`, `tectonic`, `pandoc-cli` |
| Мультимедиа и утилиты | `imagemagick`, `brightnessctl`, `ffmpeg`, `wlr-randr`, `python`, `libqalculate`, `python-gobject`, `uv` |
| Файлы и просмотр | `yazi`, `ark`, `okular`, `imv` |
| Поиск и предпросмотр | `ffmpegthumbnailer`, `7zip`, `jq`, `poppler`, `fd`, `fzf`, `zoxide`, `resvg` |
| Видео | `vlc`, `vlc-plugin-dca`, `vlc-plugin-ffmpeg`, `vlc-plugins-extra` |
| Библиотеки Zen | `gtk3`, `libxt`, `dbus-glib`, `nss`, `mailcap` |
| Архивы и оформление | `unarchiver`, `plasma-integration`, `kde-cli-tools`, `kvantum` |
| Буфер обмена, снимки и ввод | `cliphist`, `wl-clipboard`, `grim`, `slurp`, `wlsunset`, `keyd` |
| Звук | `pipewire`, `pipewire-pulse`, `pipewire-alsa`, `wireplumber` |
| Шрифты | [Noto, Emoji, CJK, JetBrains Mono и Nerd Font, Adwaita, Ghostscript, Hack, Liberation, Roboto](../install/packages/fonts.list) и [значки CustomTkinter](../share/fonts/customtkinter/). Отдельная установка через `./dotfiles install fonts` |
| Система и сеть | `git`, `curl`, `wget`, `unzip`, `man-db`, `bluez`, `bluez-utils`, `networkmanager` |

Для изображений используется imv, для видео — VLC. Пакет `vlc-plugins-extra` подтягивает дополнительные модули. DCA и FFmpeg указаны отдельно. Посмотреть установленные модули можно командой `pacman -Qq | grep '^vlc-plugin'`.

## Дополнительные шаги

- **Neovim и LVim** устанавливаются по отдельному запросу. По умолчанию выбран ответ «нет», в том числе с `--yes`. Для автоматической установки добавьте `--with-nvim`.
- **Обои** загружаются из [niri-wallpapers](https://github.com/ivanovichelovek/niri-wallpapers). Этот шаг отключается флагом `--skip-wallpapers`.
- **Оборудование.** Установщик подбирает микрокод AMD или Intel, Vulkan для AMD или Intel и прошивку SOF для звука. Для NVIDIA по запросу устанавливаются `linux-headers`, `nvidia-open-dkms` и `egl-wayland`. [Параметры оборудования](install.ru.md#драйверы-и-звук).

## Настройки и автозапуск

[Скрипт установки](../install/desktop-tools.sh) копирует недостающие файлы. Существующие задачи Zed сохраняются. В комплект входят общие задачи, тема Noctalia, сниппеты, `cph` и `asm-lsp` 0.10.1. Команда `yt-download` собирается из [исходника](../share/src/yt-download.cpp). Рядом устанавливается `zen-glass-mode`.

Syncthing запускается при входе. CUPS включается как системная служба. Остальные службы стартуют в графическом сеансе. Каждый шаг можно пропустить. С флагом `--yes` включаются все перечисленные службы.

- `downloads-sorter` перемещает файлы из загрузок по категориям. Для интеграции с qBittorrent нужен локальный файл `~/.config/downloads-sorter/qbt-password`.
- StayFree получает сведения об активном окне через `stayfree-niri-bridge`. Ярлык и обе службы добавляются только при наличии StayFree и выборе этого шага.
- ActivityWatch запускает локальный сервер 0.13.2, отслеживает заголовки окон и простой, считает нажатия клавиш и кнопок мыши. Счётчику нужен доступ к устройствам ввода. Установщик не меняет права доступа.

Архивы ActivityWatch и asm-lsp для x86_64 скачиваются из релизов GitHub и проверяются по SHA-256. Повторить отдельный шаг можно командой `./install/desktop-tools.sh activitywatch`. Допустимые варианты — `zed`, `tools`, `downloads`, `stayfree`, `syncthing`, `activitywatch`.

Для сборки AyuGram Glass 7.2.9 нужна статическая библиотека `libtg_owt`. Если её нет в репозиториях и системе, [установщик](../install/lib/ayugram-deps.sh) берёт пакет из кэша pacman или из официального архива Arch. Перед установкой он проверяет SHA-256 и подпись пакета. При ошибке проверки сборка останавливается.

Если при первой установке недоступен API GitHub, Yandex Music использует версию и контрольные суммы из [PKGBUILD](../pkgs/yamusic-rs/PKGBUILD). При обычном обновлении сбой API прерывает шаг, чтобы не ставить более старую версию.
