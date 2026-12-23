load_packages arch PKGS
PKGS=("${HW_PKGS[@]}" "${PKGS[@]}")
load_packages multilib games
steam_enabled=0
if pacman-conf --repo-list | grep -qx multilib; then
    if [[ " ${games[*]} " == *" steam "* ]]; then
        steam_enabled=1
        steam_vulkan steam_drivers "${GPU_LIST[@]}"
        PKGS+=("${steam_drivers[@]}")
    fi
    PKGS+=("${games[@]}")
elif (( ${#games[@]} )); then
    TODO+=("Steam needs [multilib] in /etc/pacman.conf. Enable it and run sudo pacman -Syu steam")
fi

if (( ! ${#PKGS[@]} )); then echo "No system packages selected" >&2; exit 2; fi
if step_ask "Official packages (${#PKGS[@]} from the repos)"; then
    # Not fatal on its own: a dead mirror or one dropped package name used to
    # abort the whole script here with nothing but pacman's own error, no TODO
    # and no summary. The steps below degrade honestly instead.
    if ! pacman -Syu --needed --noconfirm "${PKGS[@]}"; then
        warn "pacman failed — bad mirror, no network, or a renamed package"
        warn "continuing; the steps below will work with whatever did install"
        TODO+=("re-run the package install: pacman -Syu --needed ${PKGS[*]}")
    fi

    if ! install_shapes_font; then
        TODO+=("CustomTkinter font: rerun ./dotfiles install fonts")
    fi

    # Microcode only takes effect once it is referenced from the boot entry.
    # grub-mkconfig finds either vendor's image on its own, so the only
    # vendor-specific thing here is what the messages name.
    if [[ -z $UCODE_PKG ]]; then
        :
    elif command -v grub-mkconfig >/dev/null && [[ -d /boot/grub ]]; then
        step "Regenerating GRUB config (picks up $UCODE_PKG)"
        if ! grub-mkconfig -o /boot/grub/grub.cfg; then
            warn "grub-mkconfig failed — the boot config was left as it was"
            TODO+=("regenerate the boot config: grub-mkconfig -o /boot/grub/grub.cfg")
        fi
    else
        warn "GRUB not found — microcode will not load until your bootloader references it"
        TODO+=("add the $UCODE_PKG initrd to your boot entry")
    fi
else
    warn "skipped — niri, ghostty, fish and the rest are NOT installed"
    warn "the steps below assume these packages; expect them to fall short"
    TODO+=("install the base packages: pacman -S --needed ${PKGS[*]}")
fi

# ─── NVIDIA ─────────────────────────────────────────────────────────────────
# Its own step, and one that always asks even under --yes-for-all, because it is
# the only driver here that is a kernel module rather than userspace, and the
# only one that can leave the machine without a working session:
#
#   - nvidia-open-dkms supports Turing (RTX 20xx) and newer ONLY. On Maxwell or
#     Pascal it builds happily and then does not drive the card; those need
#     nvidia-dkms, which this script will not choose for you.
#   - DKMS needs linux-headers matching the running kernel. The header of this
#     script assumes them, but a base install that skipped them would produce a
#     module that never builds.
#
# egl-wayland is what lets Wayland compositors talk to the NVIDIA stack.
# nvidia_drm.modeset=1 is default-on in current packages, so the kernel cmdline
# is left alone.
NVIDIA_SUMMARY=""
if (( WANT_NVIDIA )); then
    step "NVIDIA GPU detected"
    info "nvidia-open-dkms + egl-wayland — Turing (RTX 20xx) and newer only"
    info "older cards (Maxwell/Pascal) need nvidia-dkms instead"

    NVIDIA_OK=0
    if [[ -t 0 ]]; then
        read -rp "    install nvidia-open-dkms? [y/N] " _nv
        case ${_nv,,} in y|yes) NVIDIA_OK=1 ;; esac
    else
        warn "not interactive — not installing an NVIDIA driver unasked"
    fi

    if (( NVIDIA_OK )); then
        if ! pacman -Qq linux-headers >/dev/null 2>&1; then
            warn "linux-headers is not installed — DKMS cannot build the module"
            info "installing it along with the driver"
        fi
        if install_group nvidia; then
            info "installed — if the card is pre-Turing, swap in nvidia-dkms"
            NVIDIA_SUMMARY="nvidia-open-dkms + egl-wayland (Turing+ only)"
            if (( steam_enabled )); then
                pacman -S --needed --noconfirm lib32-nvidia-utils ||
                    TODO+=("install the Steam driver with pacman -S lib32-nvidia-utils")
            fi
            TODO+=("confirm your NVIDIA card is Turing (RTX 20xx) or newer — if it is older, replace nvidia-open-dkms with nvidia-dkms")
        else
            warn "the NVIDIA driver failed to install"
            NVIDIA_SUMMARY="install FAILED"
            TODO+=("install the NVIDIA driver: pacman -S linux-headers nvidia-open-dkms egl-wayland")
        fi
    else
        warn "skipped — niri will fall back to software rendering on this GPU"
        NVIDIA_SUMMARY="declined — no driver installed"
        TODO+=("install an NVIDIA driver: pacman -S linux-headers nvidia-open-dkms egl-wayland (Turing+) or nvidia-dkms (older)")
    fi
fi
