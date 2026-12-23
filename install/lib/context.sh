# ─── preconditions ──────────────────────────────────────────────────────────
[[ $EUID -eq 0 ]] || { echo "run this with sudo: sudo $0" >&2; exit 1; }

if [[ -z ${SUDO_USER:-} || $SUDO_USER == root ]]; then
    echo "SUDO_USER is not set — run this as 'sudo $0' from your normal user," >&2
    echo "not from a root shell. AUR packages cannot be built as root." >&2
    exit 1
fi

command -v pacman >/dev/null || { echo "pacman not found — this is not Arch" >&2; exit 1; }

# ─── who this is being installed for ────────────────────────────────────────
# --yes means unattended, so it has to cover this prompt too — otherwise the one
# question asked before any step still blocks a scripted run that has a tty.
if [[ -z $USER_NAME ]]; then
    if [[ -t 0 ]] && (( ! ASSUME_YES )); then
        read -rp "install for which user? [$SUDO_USER] " USER_NAME
    fi
    USER_NAME=${USER_NAME:-$SUDO_USER}
fi

[[ $USER_NAME != root ]] || { echo "refusing to install for root" >&2; exit 1; }
# getent exits 2 for an unknown user and `set -o pipefail` would take that as
# the value of the whole substitution, killing the script without a word.
USER_HOME=$({ getent passwd "$USER_NAME" || true; } | cut -d: -f6)
[[ -n $USER_HOME ]] || { echo "no such user: $USER_NAME" >&2; exit 1; }
[[ -d $USER_HOME ]] || { echo "home directory for $USER_NAME not found" >&2; exit 1; }

# "yes for all" — asked once, before anything happens, so the whole install can
# be waved through without answering a dozen prompts. --yes presets it.
if (( ! ASSUME_YES )) && [[ -t 0 ]]; then
    read -rp "answer yes to every step from here on? [y/N] " _yesall
    case ${_yesall,,} in
        y|yes) ASSUME_YES=1; echo "  -> yes for all; --skip-* flags still apply" ;;
        *)     echo "  -> each step will ask" ;;
    esac
fi

[[ -f $REPO_ROOT/dots/niri/config.kdl ]] || { echo "config.kdl not found in $REPO_ROOT" >&2; exit 1; }

source "$SCRIPT_DIR/lib/helpers.sh"
TODO=()

# What actually happened, for the summary at the end. Steps can be declined one
# by one, so the summary has to report the result rather than restate the plan —
# it used to claim the config was linked and the shell changed even when both
# had been skipped.
DID_LINK_CONFIG=0
DID_CHANGE_SHELL=0

echo "user:   $USER_NAME ($USER_HOME)"
echo "config: $REPO_ROOT"
echo "greeter: $([[ $SKIP_GREETER == 1 ]] && echo "skipped" || echo "$GREETER")"

# yay builds as this user and calls sudo itself to install what it built. That
# is password-less only for the user who ran this script.
if [[ $USER_NAME != "$SUDO_USER" ]]; then
    warn "installing for $USER_NAME but sudo was run by $SUDO_USER —"
    warn "the AUR step will ask for $USER_NAME's password"
fi
