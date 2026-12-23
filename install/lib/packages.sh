# A local list can add packages or exclude defaults with -name.
load_packages() {
    local group=$1 file line pkg
    local -n result=$2
    local -A enabled=()
    local -a order=()
    case $group in arch|fonts|aur|multilib|neovim|nvidia|regreet|tuigreet|noctalia-greeter) ;; *) echo "Invalid package group: $group" >&2; return 2 ;; esac
    local base="$SCRIPT_DIR/packages/$group"
    local -a files=("$base.list")
    # Keep the complete Arch transaction together and apply local exclusions last.
    if [[ $group == arch ]]; then files+=("$SCRIPT_DIR/packages/fonts.list"); fi
    if [[ $group == arch || $group == fonts ]]; then files+=("$SCRIPT_DIR/packages/fonts.local"); fi
    case $group in arch|aur|multilib) files+=("$base.local") ;; esac
    for file in "${files[@]}"; do
        if [[ $file == *.local && ! -e $file ]]; then continue; fi
        if [[ ! -f $file || -L $file ]]; then echo "Invalid list: $file" >&2; return 2; fi
        while IFS= read -r line || [[ -n $line ]]; do
            line=${line%%#*}
            [[ $line =~ ^[[:space:]]*$ ]] && continue
            if [[ ! $line =~ ^[[:space:]]*(-?)([a-zA-Z0-9_+][a-zA-Z0-9_+.-]*)[[:space:]]*$ ]]; then
                echo "Invalid package entry in $file" >&2
                return 2
            fi
            pkg=${BASH_REMATCH[2]}
            if [[ -z ${enabled[$pkg]+x} ]]; then order+=("$pkg"); fi
            if [[ -n ${BASH_REMATCH[1]} ]]; then enabled[$pkg]=0; else enabled[$pkg]=1; fi
        done < "$file" || return 2
    done
    result=()
    for pkg in "${order[@]}"; do
        if (( enabled[$pkg] )); then result+=("$pkg"); fi
    done
}

install_group() {
    local -a deps
    load_packages "$1" deps || return 1
    (( ${#deps[@]} )) || return 1
    pacman -S --needed --noconfirm "${deps[@]}"
}

# Steam needs both Vulkan ABIs. Pacman picks NVIDIA first on a clean system.
steam_vulkan() {
    local -n drivers=$1
    shift
    local gpu
    drivers=()
    for gpu in "$@"; do
        case $gpu in
            intel) drivers+=(lib32-vulkan-intel) ;;
            amd) drivers+=(lib32-vulkan-radeon) ;;
        esac
    done
    # The kernel driver for NVIDIA is a separate opt-in step.
    if (( ! ${#drivers[@]} )); then
        drivers=(vulkan-swrast lib32-vulkan-swrast)
    fi
}
