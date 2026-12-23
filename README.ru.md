# dotfiles

Моё рабочее окружение для Arch Linux. Окнами управляет Niri, за панель, меню и темы отвечает Noctalia. Основные приложения — Ghostty, Yazi, Zed и Zen.

[English](README.md) · [Список программ](docs/packages.ru.md) · [Горячие клавиши](docs/desktop.ru.md)

## Первая установка

На установленной Arch Linux понадобятся Git, `base-devel` и права sudo. Если на компьютере уже настроен рабочий стол, сначала прочитайте [что изменит установщик](docs/install.ru.md).

```bash
git clone https://github.com/ivanovichelovek/dotfiles.git ~/dotfiles
cd ~/dotfiles
./dotfiles install
```

Чтобы выбрать шаги установки, ответьте «нет» на вопрос о подтверждении всех шагов. После установки оставьте папку на месте — на неё ссылаются настройки приложений.

## Обновление

Из `~/dotfiles` выполните `./dotfiles update --dry-run`, чтобы увидеть план, затем `./dotfiles update all`, чтобы обновить систему и приложения. Запускайте обе команды от обычного пользователя.

## Инструкции

- [Команды, модули и локальные настройки](docs/modules.ru.md)
- [Установка, драйверы и экран входа](docs/install.ru.md)
- [Обновление системы, отдельных программ и самого конфига](docs/updates.ru.md)
- [Настройка мониторов, окон и горячих клавиш](docs/desktop.ru.md)
- [Приложения, темы и перенос данных](docs/apps.ru.md)
- [AyuGram Glass — прозрачность, библиотеки и откат](pkgs/ayugram-glass/README.md)
