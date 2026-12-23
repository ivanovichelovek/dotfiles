# ─── hardware: microcode and GPU userspace ──────────────────────────────────
# This config was written on a Ryzen 7 5800U with integrated Radeon Vega, and
# the driver packages used to be hardcoded for it — an Intel or NVIDIA machine
# got AMD microcode it cannot use and no Vulkan driver for the GPU it has, which
# leaves niri with nothing but a software renderer. So the two vendor-specific
# things are detected here instead. --cpu / --gpu override the result.
#
# Detection reads sysfs directly rather than calling lspci: pciutils is not part
# of `base`, and the header above promises this script needs no more than base.

detect_cpu_vendor() {
    case $({ grep -m1 '^vendor_id' /proc/cpuinfo || true; } | cut -d: -f2 | tr -d ' \t') in
        AuthenticAMD) echo amd ;;
        GenuineIntel) echo intel ;;
        *)            echo none ;;
    esac
}

# Every display controller on the PCI bus, deduplicated to a vendor list. Class
# is matched on the 0x03 prefix, not on 0x030000: a laptop dGPU in an Optimus
# pair reports 0x030200 ("3D controller"), and matching only VGA would miss the
# discrete card on exactly the hybrid machines this is for.
detect_gpu_vendors() {
    local dev class vendor found=() v
    for dev in /sys/bus/pci/devices/*/; do
        [[ -r $dev/class && -r $dev/vendor ]] || continue
        class=$(<"$dev/class")
        [[ $class == 0x03* ]] || continue
        vendor=$(<"$dev/vendor")
        case $vendor in
            0x1002) v=amd ;;            # AMD/ATI
            0x8086) v=intel ;;
            0x10de) v=nvidia ;;
            # Everything else is a virtual or management adapter (VMware 0x15ad,
            # QEMU 0x1234, virtio 0x1af4, Cirrus 0x1013, ASPEED BMC 0x1a03).
            # Those run on mesa's software path and need no vendor driver.
            *) continue ;;
        esac
        [[ " ${found[*]-} " == *" $v "* ]] || found+=("$v")
    done
    # Unconditionally, and never a non-zero status: a machine with no GPU this
    # knows about is a normal outcome (a VM), not a failure, and returning 1
    # under `set -e` would kill the script there.
    echo "${found[*]-}"
}

# Which path the sound hardware is actually on, which decides one package:
# sof-firmware. It used to be hardcoded absent, with a comment explaining that
# on this laptop sound runs through snd_hda_intel and installing SOF firmware
# could make the kernel bind snd_sof_amd_renoir instead and move audio onto a
# path that does not work — breaking working sound rather than fixing anything.
# That reasoning is right, and it is also specific to machines where the legacy
# path works. Modern Intel laptops (Tiger Lake and later) and AMD Rembrandt or
# newer are DSP-only: without sof-firmware they have no sound at all.
#
#   sof      a snd_sof driver is BOUND to the audio hardware -> firmware needed
#   hda      no SOF driver bound and ALSA already has a card -> leave it alone
#   unknown  audio hardware, no driver bound, no card -> reported, not guessed
#   none     no audio hardware at all (a VM)
#
# Bound, not merely loaded: this very laptop has ten snd_sof_amd_* modules
# loaded and sound working through snd_hda_intel with no sof-firmware
# installed, so "is the module loaded" would get exactly this machine wrong.
detect_audio_path() {
    local dev class drv sof=0 have_audio=0
    for dev in /sys/bus/pci/devices/*/; do
        [[ -r $dev/class ]] || continue
        class=$(<"$dev/class")
        # 0x0401 multimedia audio, 0x0403 audio device, 0x0480 "other
        # multimedia" — which is where the AMD Audio Coprocessor lives.
        [[ $class == 0x04* ]] || continue
        have_audio=1
        # -L, not readlink -f: `readlink -f` canonicalises a path that does not
        # exist and happily returns …/driver for a device with nothing bound.
        [[ -L $dev/driver ]] || continue
        drv=$(basename "$(readlink "$dev/driver")")
        [[ $drv == snd_sof* ]] && sof=1
    done
    if   (( sof )); then echo sof
    # A leading-digit line is a card. Matching the text ALSA prints when there
    # are none ("--- no soundcards ---") would be the fragile way round.
    elif grep -qE '^ *[0-9]+ \[' /proc/asound/cards 2>/dev/null; then echo hda
    elif (( have_audio )); then echo unknown
    else echo none
    fi
}

# ── the internal panel, for the output scale ────────────────────────────────
# Nothing in this repo sets `scale`, so niri uses 1. That is right for the
# 1920x1200 panel this config was written on (141 dpi) and wrong for the 3:2
# HiDPI panels that ship in current laptops — a MateBook X Pro is 3000x2000 at
# 259 dpi, where scale 1 renders everything at about half the intended size.
#
# Echoes "<connector> <pixels_wide> <pixels_high> <mm_wide>", or nothing.
detect_panel() {
    local dir conn mode px_w px_h mm_w
    for dir in /sys/class/drm/*/; do
        conn=$(basename "$dir")
        # card1-eDP-1 -> eDP-1. Internal panels only: an external monitor's
        # correct scale depends on how far away it is, which sysfs cannot say.
        conn=${conn#*-}
        case $conn in eDP*|LVDS*|DSI*) ;; *) continue ;; esac
        [[ -r $dir/status && $(<"$dir/status") == connected ]] || continue

        # First line of `modes` is the preferred mode, which for a laptop panel
        # is its native resolution.
        mode=$({ head -1 "$dir/modes" 2>/dev/null || true; })
        [[ $mode =~ ^([0-9]+)x([0-9]+) ]] || continue
        px_w=${BASH_REMATCH[1]}; px_h=${BASH_REMATCH[2]}

        mm_w=$(edid_width_mm "$dir/edid") || continue
        (( mm_w > 0 )) || continue

        echo "$conn $px_w $px_h $mm_w"
        return 0
    done
    return 0
}

# Physical width in mm from an EDID blob. Prefers the first detailed timing
# descriptor, which carries mm; falls back to bytes 21/22, which are whole
# centimetres and so up to ~3% out.
#
# sysfs reports these files as zero-length, so `[[ -s ]]` is not a usable test —
# read the bytes and count them instead.
edid_width_mm() {
    local file=$1 bytes mm_w
    [[ -r $file ]] || return 1
    # Unquoted on purpose: od prints eight lines, and word splitting on IFS is
    # what flattens them into one array. `read -ra` would take the first line
    # only — sixteen bytes, sixteen short of even reaching the size fields.
    # -v matters too: without it od folds the EDID's long runs of equal bytes
    # into a "*" and every offset after the first run comes out wrong.
    # shellcheck disable=SC2207
    bytes=( $(od -An -v -tu1 -N 128 "$file" 2>/dev/null) )
    (( ${#bytes[@]} >= 72 )) || return 1
    # Byte 0 of a valid EDID is 0x00 and bytes 1-7 are 0xFF.
    (( bytes[0] == 0 && bytes[1] == 255 )) || return 1

    # Bytes 54-55 are the descriptor's pixel clock; zero means this is a text
    # descriptor rather than a detailed timing, and has no size in it.
    if (( bytes[54] != 0 || bytes[55] != 0 )); then
        # 66 = low 8 bits of width, high nibble of 68 = its top 4 bits.
        mm_w=$(( ((bytes[68] >> 4) << 8) | bytes[66] ))
        (( mm_w > 0 )) && { echo "$mm_w"; return 0; }
    fi
    (( bytes[21] > 0 )) && { echo $(( bytes[21] * 10 )); return 0; }
    return 1
}

# Pixels + physical width -> the scale to write, in quarters (niri takes
# fractional scales, and quarters are the granularity people actually use).
#
# The divisor is a target of ~130 logical dpi rather than the nominal 96: at 96
# every mainstream laptop panel would be scaled up, including the 141 dpi one
# this config runs on, where 1 is correct. Checked against real panels —
# 141 dpi -> 1, 162 -> 1.25, 185 -> 1.5, 210 -> 1.5, 259 -> 2.
panel_scale_quarters() {
    local px_w=$1 mm_w=$2 dpi q
    dpi=$(( (px_w * 254 + mm_w * 5) / (mm_w * 10) ))
    q=$(( (dpi * 4 + 65) / 130 ))
    (( q < 4 ))  && q=4
    (( q > 12 )) && q=12
    echo "$q $dpi"
}

# 4 -> "1", 5 -> "1.25", 8 -> "2" … KDL wants a bare number, not "1.50".
quarters_to_scale() {
    case $1 in
        4) echo 1 ;;    5) echo 1.25 ;;  6) echo 1.5 ;;   7) echo 1.75 ;;
        8) echo 2 ;;    9) echo 2.25 ;; 10) echo 2.5 ;;  11) echo 2.75 ;;
        *) echo 3 ;;
    esac
}

step "Hardware"
[[ -n $CPU_VENDOR ]] || CPU_VENDOR=$(detect_cpu_vendor)
if [[ -n $GPU_VENDORS ]]; then
    read -ra GPU_LIST <<<"${GPU_VENDORS//,/ }"
else
    read -ra GPU_LIST <<<"$(detect_gpu_vendors)"
fi

# The microcode package is referenced again by the GRUB step below, which is
# what actually makes it load, so keep the name rather than only the vendor.
UCODE_PKG=""
case $CPU_VENDOR in
    amd)   UCODE_PKG=amd-ucode ;;
    intel) UCODE_PKG=intel-ucode ;;
esac

# Microcode is NOT part of `base`. Without it the CPU runs on the errata that
# shipped in its silicon.
#
# Each branch also leaves a one-line CPU_SUMMARY / GPU_SUMMARY / AUDIO_SUMMARY
# for the report at the end: the whole point of detecting hardware is that the
# user no longer knows from reading the script what they got, so the run has to
# tell them — and name what it decided NOT to do.
HW_PKGS=()
if [[ -n $UCODE_PKG ]]; then
    info "CPU: $CPU_VENDOR -> $UCODE_PKG"
    HW_PKGS+=("$UCODE_PKG")
    CPU_SUMMARY="$CPU_VENDOR -> $UCODE_PKG"
elif [[ $CPU_VENDOR == none ]]; then
    CPU_SUMMARY="microcode skipped"
else
    warn "unknown CPU vendor — no microcode package; pass --cpu amd|intel to force one"
    CPU_SUMMARY="unknown vendor — no microcode installed"
    TODO+=("work out your CPU vendor and install its microcode: pacman -S amd-ucode | intel-ucode, then regenerate the boot config")
fi

# A base install has no GPU userspace at all. mesa is unconditional (it carries
# the OpenGL drivers for all three vendors and the software fallback); the
# Vulkan driver is per-vendor, and niri needs one to render on the GPU.
#
# NVIDIA is deliberately absent here — it is a DKMS kernel module, not just
# userspace, and gets its own step further down.
WANT_NVIDIA=0
GPU_PARTS=()
for _v in ${GPU_LIST[@]+"${GPU_LIST[@]}"}; do
    case $_v in
        amd)    info "GPU: AMD -> vulkan-radeon"
                HW_PKGS+=(vulkan-radeon); GPU_PARTS+=("AMD -> vulkan-radeon") ;;
        intel)  info "GPU: Intel -> vulkan-intel"
                HW_PKGS+=(vulkan-intel);  GPU_PARTS+=("Intel -> vulkan-intel") ;;
        nvidia) info "GPU: NVIDIA -> asked about separately below"
                WANT_NVIDIA=1 ;;
        none)   ;;
    esac
done
if (( ${#GPU_PARTS[@]} )); then
    GPU_SUMMARY=$(IFS=';'; echo "${GPU_PARTS[*]}")
else
    GPU_SUMMARY="none detected — mesa software rendering"
    if (( ! WANT_NVIDIA )); then
        warn "no AMD/Intel/NVIDIA GPU found — mesa's software renderer only"
        warn "on a VM that is expected; on real hardware pass --gpu amd|intel|nvidia"
        # Only worth a TODO on real hardware: in a VM this is the right answer.
        if [[ $(detect_virt) == none ]]; then
            TODO+=("no GPU driver was installed — identify your GPU and re-run with --gpu amd|intel|nvidia")
        fi
    fi
fi

# Audio. alsa-ucm-conf is unconditional and lives in PKGS below; the only
# decision here is sof-firmware, and only two of the four outcomes decide it.
[[ -n $AUDIO_PATH ]] || AUDIO_PATH=$(detect_audio_path)
AUDIO_SUMMARY=""
case $AUDIO_PATH in
    sof)
        info "Audio: a SOF driver is bound -> sof-firmware"
        HW_PKGS+=(sof-firmware)
        AUDIO_SUMMARY="SOF path -> sof-firmware"
        ;;
    hda)
        info "Audio: legacy HDA path, ALSA already has a card -> no sof-firmware"
        info "  installing it could move audio onto the SOF path and break what works"
        AUDIO_SUMMARY="HDA path, works -> sof-firmware deliberately not installed"
        ;;
    unknown)
        # Deliberately not installed for you. sof-firmware alone does not make
        # SOF audio work — it changes which driver binds on the NEXT boot, and
        # a card that enumerates but stays silent is harder to debug than no
        # card at all. So this is reported and left as a decision.
        warn "Audio: hardware present but no sound card and no driver bound"
        warn "  sof-firmware is the usual fix — not installed, since it can only"
        warn "  be judged after a reboot. Re-run with --audio sof to take it."
        TODO+=("no sound card is registered: try 'pacman -S sof-firmware' and reboot (or re-run with --audio sof)")
        AUDIO_SUMMARY="no card detected — see 'Still to do'"
        ;;
    none)
        info "Audio: no audio hardware found"
        AUDIO_SUMMARY="no audio hardware"
        ;;
esac

# The internal panel. Only the numbers are worked out here; the file is written
# in the config step below, which is the one that may be skipped with
# --skip-link and the one that already owns config.d.
PANEL_CONN=""; PANEL_SCALE=""; PANEL_LOGICAL_W=""
PANEL_PX_W=""; PANEL_PX_H=""; PANEL_MM_W=""; PANEL_DPI=""
# `|| true` is load-bearing: with no internal panel detect_panel prints nothing,
# read hits EOF and returns 1, and `set -e` would end the whole install right
# here — on exactly the machines with nothing to configure (desktops, VMs).
read -r PANEL_CONN PANEL_PX_W PANEL_PX_H PANEL_MM_W < <(detect_panel) || true
if [[ -n $PANEL_CONN ]]; then
    read -r _q PANEL_DPI < <(panel_scale_quarters "$PANEL_PX_W" "$PANEL_MM_W")
    PANEL_SCALE=$(quarters_to_scale "$_q")
    PANEL_LOGICAL_W=$(( PANEL_PX_W * 4 / _q ))
    if (( _q > 4 )); then
        info "Panel: $PANEL_CONN ${PANEL_PX_W}x${PANEL_PX_H}, ${PANEL_DPI} dpi -> scale $PANEL_SCALE"
        PANEL_SUMMARY="$PANEL_CONN ${PANEL_PX_W}x${PANEL_PX_H} @ ${PANEL_DPI}dpi -> scale $PANEL_SCALE"
    else
        info "Panel: $PANEL_CONN ${PANEL_PX_W}x${PANEL_PX_H}, ${PANEL_DPI} dpi -> scale 1, nothing to write"
        PANEL_SUMMARY="$PANEL_CONN ${PANEL_PX_W}x${PANEL_PX_H} @ ${PANEL_DPI}dpi -> scale 1 (default)"
    fi
else
    info "Panel: no internal display found — leaving the scale alone"
    PANEL_SUMMARY="no internal panel — scale left at 1"
fi
