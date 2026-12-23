# Программы и обновление Arch Linux

В корне репозитория запустите `./update.sh --dry-run` для просмотра плана.
Команда `./update.sh all` запускается от обычного пользователя. Сначала она обновляет
Arch через pacman. При ошибке этого шага скрипт останавливается. Затем он обрабатывает
установленные компоненты и в конце сообщает об ошибках. Подтверждения pacman и yay
остаются интерактивными. Для сборки нужны base-devel и свободное место на диске.

| Команда после ./update.sh | Действие |
|---|---|
| system | Обновить пакеты Arch с учётом настроек pacman |
| aur | Обновить пакеты AUR через yay, включая версии из Git |
| niri | При ошибке запуска niri-git пересобрать его через yay, проверить конфиг |
| noctalia | Собрать [Noctalia](https://github.com/noctalia-dev/noctalia) из main. При первом переходе подтвердите замену noctalia-git пакетом noctalia-github. Флаг --check показывает ревизию |
| ayugram | Обновить [AyuGram Glass](../pkgs/ayugram-glass/). Флаг --check проверяет патчи |
| ayugram --check-libs | Найти отсутствующие библиотеки, ошибки символов и несовпадения SONAME |
| ayugram --repair | Пересобрать установленную версию при несовместимости библиотек. Встроено в system, aur и all |
| music | Обновить Yandex Music из [SpolzerMod/yamusic-rs](https://github.com/SpolzerMod/yamusic-rs) с проверкой SHA-256 релиза |
| zen | Обновить /opt/zen с помощью install/zen-install.sh. Перед этим закройте Zen |
| wallpaper | Обновить [RandomWallpaper](https://github.com/ivanovichelovek/RandomWallpaper) из GitHub Releases с проверкой SHA256SUMS или через uv для установки через uv |
| flatpak | Обновить приложения и среды выполнения Flatpak |
| config | Отдельно получить изменения dotfiles через git pull --ff-only. В all не входит |

После обновления проверьте `niri validate` перед выходом из сеанса. Скрипт не перезапускает рабочий стол.

## Установка по умолчанию

Список отражает выбор всех шагов [bootstrap.sh](../install/bootstrap.sh) с ответами по умолчанию.
Указаны прямые пакеты. Зависимости сборок перечислены в [рецепте Noctalia](../pkgs/noctalia/PKGBUILD)
и [рецепте AyuGram](../pkgs/ayugram-glass/PKGBUILD).

### Официальные репозитории Arch

Для изображений используется imv, для видео — VLC. Включены все четыре явно установленных пакета VLC с исходной машины.

| Группа | Пакеты |
|---|---|
| Графика и рабочий стол | `mesa`, `alsa-ucm-conf`, `power-profiles-daemon`, `niri`, `xdg-desktop-portal-gtk`, `xdg-desktop-portal-gnome`, `polkit-gnome`, `xdg-user-dirs`, `qt6-wayland`, `xorg-xwayland`, `xwayland-satellite`, `xcb-util-cursor` |
| Терминал и редакторы | `fish`, `ghostty`, `zed`, `starship`, `eza` |
| Документы и разработка | `ripgrep`, `clang`, `typst`, `tinymist`, `tectonic`, `pandoc-cli` |
| Мультимедиа и утилиты | `imagemagick`, `brightnessctl`, `ffmpeg`, `wlr-randr`, `python`, `libqalculate`, `python-gobject`, `gtk4`, `librsvg`, `uv` |
| Файлы и просмотр | `yazi`, `ark`, `okular`, `imv` |
| Поиск и предпросмотр | `ffmpegthumbnailer`, `7zip`, `jq`, `poppler`, `fd`, `fzf`, `zoxide`, `resvg` |
| Видео | `vlc`, `vlc-plugin-dca`, `vlc-plugin-ffmpeg`, `vlc-plugins-extra` |
| Библиотеки Zen | `gtk3`, `libxt`, `dbus-glib`, `nss`, `mailcap` |
| Архивы и оформление | `unarchiver`, `plasma-integration`, `kde-cli-tools`, `kvantum` |
| Буфер обмена, снимки и ввод | `cliphist`, `wl-clipboard`, `grim`, `slurp`, `wlsunset`, `keyd` |
| Звук | `pipewire`, `pipewire-pulse`, `pipewire-alsa`, `wireplumber` |
| Шрифты | `noto-fonts`, `noto-fonts-emoji`, `noto-fonts-cjk`, `ttf-jetbrains-mono-nerd` |
| Система и сеть | `git`, `curl`, `wget`, `unzip`, `man-db`, `bluez`, `bluez-utils`, `networkmanager` |

Для входа по умолчанию ставятся `greetd` и `noctalia-greeter` из Arch. Альтернативы через --greeter включают regreet с cage, tuigreet и отключение экрана входа.

### AUR

Если yay отсутствует, устанавливается `yay-bin`. Затем устанавливаются `darkly-bin`, `happ-desktop-bin`.

### GitHub и локальные сборки

- Noctalia из ветки main и AyuGram Glass с восемью патчами.
- Zen Browser из официального архива.
- RandomWallpaper через uv при настройке Niri. Существующий пакет pacman сохраняется.
- Yandex Music из SpolzerMod/yamusic-rs и отдельная коллекция обоев.
- Утилиты рабочего стола из [bin/](../bin/), включая Bookshelf и генератор темы Telegram.

### По желанию

Neovim с LVim вынесен в отдельный шаг `[y/N]`. Для установки без диалога передайте `--with-nvim`. Один `--yes` его пропускает.

### В зависимости от оборудования

- Микрокод amd-ucode или intel-ucode, vulkan-radeon или vulkan-intel, sof-firmware.
- Для NVIDIA требуется явное согласие на linux-headers, nvidia-open-dkms и egl-wayland.
