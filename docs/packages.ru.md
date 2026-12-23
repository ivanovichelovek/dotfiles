# Что устанавливает bootstrap.sh

[На главную](../README.ru.md) · [Параметры установки](install.ru.md) · [Обновление](updates.ru.md)

При обычной установке вы получаете Niri с панелью Noctalia, терминал Ghostty, файловый менеджер Yazi, редактор Zed и браузер Zen. Программы для отдельных задач можно пропустить на соответствующем шаге.

## Откуда берутся программы

| Программа | Источник и способ установки |
|---|---|
| Niri | Пакет `niri` из Arch |
| Noctalia | [Исходники GitHub](https://github.com/noctalia-dev/noctalia), ветка `main`. [Локальный рецепт](../pkgs/noctalia/PKGBUILD) собирает пакет `noctalia-github` |
| Экран входа | `greetd` и `noctalia-greeter` из Arch. Можно выбрать другой вариант или оставить свой |
| AyuGram Glass | [Сборка с патчами прозрачности](../pkgs/ayugram-glass/README.md) |
| Yandex Music | [Релиз SpolzerMod/yamusic-rs](https://github.com/SpolzerMod/yamusic-rs), упакованный в [пакет Arch](../pkgs/yamusic-rs/PKGBUILD) |
| Zen | [Официальный архив](https://github.com/zen-browser/desktop/releases), установка в `/opt/zen` |
| RandomWallpaper | [GitHub](https://github.com/ivanovichelovek/RandomWallpaper) через uv при настройке Niri. Установленный через pacman пакет сохраняется |
| Darkly и Happ | AUR, пакеты `darkly-bin` и `happ-desktop-bin`. При отсутствии yay установщик сначала ставит `yay-bin` |

## Основной список Arch

Пакеты в таблице устанавливаются одним шагом. Зависимости сборки смотрите в рецептах по ссылкам выше. Актуальный список задаёт массив `PKGS` в [bootstrap.sh](../install/bootstrap.sh).

| Группа | Пакеты |
|---|---|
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
| Шрифты | `noto-fonts`, `noto-fonts-emoji`, `noto-fonts-cjk`, `ttf-jetbrains-mono-nerd` |
| Система и сеть | `git`, `curl`, `wget`, `unzip`, `man-db`, `bluez`, `bluez-utils`, `networkmanager` |

Для изображений используется imv, для видео — VLC. Пакет `vlc-plugins-extra` подтягивает дополнительные модули. DCA и FFmpeg указаны отдельно. Посмотреть установленные модули можно командой `pacman -Qq | grep '^vlc-plugin'`.

## Дополнительные шаги

- **Neovim и LVim** устанавливаются по отдельному запросу. По умолчанию выбран ответ «нет», в том числе с `--yes`. Для автоматической установки добавьте `--with-nvim`.
- **Обои** загружаются из [niri-wallpapers](https://github.com/ivanovichelovek/niri-wallpapers). Этот шаг отключается флагом `--skip-wallpapers`.
- **Оборудование.** Установщик подбирает микрокод AMD или Intel, Vulkan для AMD или Intel и прошивку SOF для звука. Для NVIDIA по запросу устанавливаются `linux-headers`, `nvidia-open-dkms` и `egl-wayland`. [Параметры оборудования](install.ru.md#драйверы-и-звук).
