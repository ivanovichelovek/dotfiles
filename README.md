# dotfiles

My Arch Linux desktop uses Niri for window management and Noctalia for the panel, launcher and themes. The default apps include Ghostty, Yazi, Zed and Zen.

[Русская версия](README.ru.md) · [Package list](docs/packages.ru.md) · [Shortcuts](docs/desktop.ru.md)

## First install

Start with an existing Arch Linux installation, Git, `base-devel` and sudo access. Back up your desktop settings first. The installer can replace configuration links, change your login shell and enable greetd.

```bash
git clone https://github.com/ivanovichelovek/dotfiles.git ~/dotfiles
cd ~/dotfiles
./dotfiles install
```

Decline “yes for all” to choose individual steps. Use `--skip-greeter` to keep your login manager. Keep the checkout in place because apps link to it.

## Updates

From `~/dotfiles`, run `./dotfiles update --dry-run` to review the plan, then `./dotfiles update all` to update the system and apps. Run both as your regular user. Use `./dotfiles update config` separately to pull changes to this repository.

## Guides in Russian

- [Commands, modules and local overrides (Russian)](docs/modules.ru.md)
- [Installation, drivers and login screen](docs/install.ru.md)
- [Updates and troubleshooting](docs/updates.ru.md)
- [Displays, windows and key bindings](docs/desktop.ru.md)
- [Applications, themes and data migration](docs/apps.ru.md)
- [AyuGram Glass, library checks and rollback](pkgs/ayugram-glass/README.md)
