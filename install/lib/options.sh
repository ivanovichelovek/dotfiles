# ─── options ────────────────────────────────────────────────────────────────
WITH_NVIM=0
SKIP_AUR=0
SKIP_GREETER=0
SKIP_LINK=0
SKIP_WALLPAPERS=0
ASSUME_YES=0        # 1: never ask, do every step (set by --yes or "yes for all")
GREETER="noctalia"  # regreet | noctalia | tuigreet | none
USER_NAME=""        # empty: ask, defaulting to $SUDO_USER
# Drivers. Empty means detect from the hardware (see "hardware" below); the
# flags exist to override a wrong guess — and to exercise the Intel and NVIDIA
# paths on a machine that has neither.
CPU_VENDOR=""       # empty: detect. amd | intel | none
GPU_VENDORS=""      # empty: detect. comma-separated: amd,intel,nvidia,none
AUDIO_PATH=""       # empty: detect. sof | hda | none
# The image set lives in its own repository, not in a branch here: `git clone`
# fetches every branch, so images on a branch next to the config would have
# ridden along with every clone anyway.
WALLPAPER_REPO="https://github.com/ivanovichelovek/niri-wallpapers.git"
# random-wallpaper used to live in bin/; it is a standalone app now, installed
# from here by the config step.
RANDOM_WALLPAPER_REPO="https://github.com/ivanovichelovek/RandomWallpaper.git"

usage() {
    sed -n '2,16p' "$0" | sed 's/^# \?//'
    cat <<'EOF'

Every step asks before it runs; the first question offers "yes for all" to
answer them in one go. Answering no to a step skips it and moves on.

Options:
  --list             show available modules
  --only <name>      run one module
  --plan             print the selected modules without sudo
  -y, --yes          don't ask anything, run every step (for unattended runs)
                     the NVIDIA driver is the one exception: it always asks,
                     and is skipped with a TODO when there is no tty
  --with-nvim        opt in to Neovim and LVim (off even with --yes)
  --skip-aur         skip yay and AUR packages including Noctalia
  --skip-greeter     don't install or enable a display manager
  --skip-link        install packages only, don't touch ~/.config
  --skip-wallpapers  don't fetch the wallpaper set
  --greeter <name>   noctalia (default) | regreet | tuigreet | none
  --user <name>      install for this user (default: ask, offering $SUDO_USER)
  --cpu <vendor>     microcode: amd | intel | none (default: detect)
  --gpu <vendors>    GPU userspace: amd | intel | nvidia | none, comma-separated
                     for a hybrid machine (default: detect)
  --audio <path>     sof (install sof-firmware) | hda | none (default: detect)
  -h, --help         this text

A --skip-* flag wins over the prompt: that step is never offered.
EOF
}

while [[ $# -gt 0 ]]; do
    case $1 in
        --only) ONLY=${2:?--only needs a module}; shift 2 ;;
        --list) printf '%s\n' "${MODULES[@]}"; exit 0 ;;
        --plan) PLAN=1; shift ;;
        --with-nvim)    WITH_NVIM=1; shift ;;
        --skip-aur)     SKIP_AUR=1; shift ;;
        --skip-greeter) SKIP_GREETER=1; shift ;;
        --skip-link)    SKIP_LINK=1; shift ;;
        --skip-wallpapers) SKIP_WALLPAPERS=1; shift ;;
        -y|--yes)       ASSUME_YES=1; shift ;;
        --greeter)      GREETER=${2:?--greeter needs a value}; shift 2 ;;
        --user)         USER_NAME=${2:?--user needs a value}; shift 2 ;;
        --cpu)          CPU_VENDOR=${2:?--cpu needs a value}; shift 2 ;;
        --gpu)          GPU_VENDORS=${2:?--gpu needs a value}; shift 2 ;;
        --audio)        AUDIO_PATH=${2:?--audio needs a value}; shift 2 ;;
        -h|--help)      usage; exit 0 ;;
        *) echo "unknown argument: $1" >&2; usage; exit 1 ;;
    esac
done

# Validate up front — otherwise a typo here is only caught after every package
# is installed and the login shell has already been changed.
case $GREETER in
    regreet|noctalia|tuigreet|none) ;;
    *) echo "unknown greeter: $GREETER (regreet|noctalia|tuigreet|none)" >&2; exit 1 ;;
esac

case ${CPU_VENDOR:-detect} in
    detect|amd|intel|none) ;;
    *) echo "unknown --cpu: $CPU_VENDOR (amd|intel|none)" >&2; exit 1 ;;
esac

case ${AUDIO_PATH:-detect} in
    detect|sof|hda|none) ;;
    *) echo "unknown --audio: $AUDIO_PATH (sof|hda|none)" >&2; exit 1 ;;
esac

if [[ -n $GPU_VENDORS ]]; then
    IFS=, read -ra _gpu_check <<<"$GPU_VENDORS"
    for _g in "${_gpu_check[@]}"; do
        case $_g in
            amd|intel|nvidia|none) ;;
            *) echo "unknown --gpu: $_g (amd|intel|nvidia|none)" >&2; exit 1 ;;
        esac
    done
fi
