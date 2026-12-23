# ayugram-glass

AyuGram Desktop, the AUR `ayugram-desktop` package plus `patches/`, so a
theme whose `windowBg` is fully transparent turns the whole window into
glass: one tint over the desktop niri blurs, chat included, text opaque.
`bin/noctalia-telegram-theme` writes such a theme on every wallpaper change:
`~/.config/telegram-desktop/themes/noctalia-clear.tdesktop-theme`.

| patch | what |
|---|---|
| 0001 | the chat background: the translucent window colour, not a picture over white |
| 0002 | the window tints itself once; widgets drop `WA_OpaquePaintEvent` (`AYUGRAM_GLASS_DEBUG=<file>` dumps the widget tree) |
| 0003 | `windowGlassTint`, the palette key for that tint |
| 0004 | profile action buttons take the hover wash |
| 0005 | Discuss hides Mute, which it covers |
| 0006 | the chat list's animated-preview band has alpha |
| 0007 | `RowsScrollCache` row images are cleared and have alpha (no smear while scrolling) |
| 0008 | popup menus paint `menuBg` / `menuBgOver`, not `windowBg` (transparent in glass, so menus were see-through) |

With an opaque theme every patch is a no-op.

Запускайте из pkgs/ayugram-glass от обычного пользователя.

- `./update.sh --check` получает рецепт AUR, проверяет архивы и применяет патчи без компиляции и установки.
- `./update.sh --cached-check` использует локальный кэш AUR. Недостающие архивы всё равно скачиваются.
- `./update.sh` показывает изменения рецепта, собирает новую версию и вызывает sudo pacman -U. После установки перезапустите AyuGram.

Нужны git, base-devel и sudo. Кэш AUR хранится в `$XDG_CACHE_HOME/ayugram-glass/aur.git` (по умолчанию в ~/.cache).
Рецепт AUR выполняется как код, включая режим проверки. Используйте доверенный источник.
Файл aur-base хранит исходный коммит AUR для трёхстороннего слияния.
После установки можно зафиксировать изменения PKGBUILD, .SRCINFO и aur-base в Git.
Если патч перестанет применяться, исправьте его в patches/ и повторите проверку.

Сборка идёт во временной папке проекта, которая удаляется при выходе.
Оставьте запас в несколько десятков ГиБ. Архивы берутся из
каталога пакета, если они там есть. Другой каталог задаётся
переменной AYUGRAM_CACHE.

В packages/ хранятся текущая и предыдущая сборки. Старые пакеты Glass удаляются
после успешной установки. Для отката выберите нужную версию по имени файла.
Например, для исходной сборки выполните

    sudo pacman -U packages/ayugram-desktop-glass-7.2.9-1-x86_64.pkg.tar.zst

Если установленный бинарный файл отличается от сохранённого, скрипт остановится
до сборки. Поместите в packages/ соответствующий установленной версии пакет.

## Обновления системных библиотек

Из корня dotfiles запустите `./update.sh ayugram --check-libs` для диагностики.
Проверка использует `ldd -r` и `readelf` из binutils. Она ищет отсутствующие
библиотеки, неразрешённые символы и несовпадения SONAME, включая случаи,
когда новую библиотеку скопировали под старым именем. Она не проверяет
плагины, загружаемые только во время работы, и не гарантирует совместимость
при изменении поведения функций без смены их имён.

`./update.sh ayugram --repair` пересобирает установленную версию из локального
рецепта только при ошибке проверки. Для загрузки исходников может понадобиться
сеть. Восстановление автоматически выполняется после команд `system` и `aur`.
В режиме `all` проверка совмещена с обновлением AyuGram. Если AUR недоступен,
скрипт пробует восстановить текущую версию. Изменённый рецепт AUR требует
подтверждения. Если его нельзя применить, используйте отдельный режим `--repair`.

Скрипт проверяет исполняемый файл из пакета перед установкой и повторяет
проверку после неё. При пересборке с тем же именем предыдущий архив хранится
в `pkgs/ayugram-glass/packages/previous/`. Файлы библиотек в /usr/lib скрипт
не копирует и не переименовывает. Если несовместимость идёт от другой
зависимости, может потребоваться обновить или пересобрать и её.
