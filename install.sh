#!/bin/bash
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES_FILE="${SCRIPT_DIR}/packages.conf"
STOW_PACKAGES=(bash gtk hypr kitty rofi waybar zsh)

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
DIM='\033[2m'
BOLD='\033[1m'
NC='\033[0m'

# Data loaded from packages.conf
CATEGORIES=()
declare -A CATEGORY_PKGS
declare -A PKG_DESC
declare -A INSTALLED_PKGS

trim() {
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

load_installed_packages() {
    if command -v pacman &> /dev/null; then
        local pkg
        while IFS= read -r pkg; do
            INSTALLED_PKGS["$pkg"]=1
        done < <(pacman -Qq 2>/dev/null)
    fi
}

parse_packages_file() {
    if [[ ! -f "$PACKAGES_FILE" ]]; then
        echo -e "${RED}Error: ${PACKAGES_FILE} not found.${NC}"
        exit 1
    fi

    local current_cat=""
    local line pkg desc

    while IFS= read -r line || [[ -n "$line" ]]; do
        line="$(trim "$line")"
        [[ -z "$line" || "$line" == \#* ]] && continue

        if [[ "$line" =~ ^\[([a-zA-Z0-9_-]+)\]$ ]]; then
            current_cat="${BASH_REMATCH[1]}"
            if [[ -z "${CATEGORY_PKGS[$current_cat]+x}" ]]; then
                CATEGORIES+=("$current_cat")
                CATEGORY_PKGS["$current_cat"]=""
            fi
            continue
        fi

        if [[ -z "$current_cat" ]]; then
            echo -e "${YELLOW}Warning: ignoring line outside any category: ${line}${NC}"
            continue
        fi

        if [[ "$line" == *"|"* ]]; then
            pkg="$(trim "${line%%|*}")"
            desc="$(trim "${line#*|}")"
        else
            pkg="$line"
            desc=""
        fi

        [[ -z "$pkg" ]] && continue

        CATEGORY_PKGS["$current_cat"]+="${pkg}"$'\n'
        PKG_DESC["$pkg"]="$desc"
    done < "$PACKAGES_FILE"
}

print_usage() {
    cat <<EOF
Usage: ./install.sh [options] [categories...]

Options:
  -a, --all     Install all categories, configure zram, SDDM, stow, and /etc/skel
  -l, --list    List all categories, packages, and descriptions
  -s, --stow    Only symlink dotfiles for the current user using GNU Stow
  --sddm [file] Only configure SDDM theme and wallpaper (from /usr/share/wallpapers/ or path)
  --skel        Only install/update the centralized .dotfiles template in /etc/skel
  -h, --help    Show this help message

Examples:
  ./install.sh                     Interactive mode (prompts Y/n per step)
  ./install.sh core shell          Install only the 'core' and 'shell' categories
  ./install.sh --all               Full non-interactive setup
  ./install.sh --stow              Only symlink dotfiles for current user
  ./install.sh --sddm crimson-bonsai.mp4  Configure SDDM with a specific wallpaper
  ./install.sh --skel              Only update /etc/skel/.dotfiles for new users
EOF
}

print_category() {
    local cat="$1"
    local pkg desc status
    echo -e "\n${BOLD}${BLUE}[${cat}]${NC}"
    while IFS= read -r pkg; do
        [[ -z "$pkg" ]] && continue
        desc="${PKG_DESC[$pkg]}"
        if [[ -n "${INSTALLED_PKGS[$pkg]+x}" ]]; then
            status="${GREEN}[installed]${NC}"
        else
            status="${YELLOW}[pending]  ${NC}"
        fi
        printf "  %-34s %b  %b%s%b\n" "$pkg" "$status" "$DIM" "$desc" "$NC"
    done <<< "${CATEGORY_PKGS[$cat]}"
}

ensure_yay() {
    if command -v yay &> /dev/null; then
        echo -e "${GREEN}==> yay is already installed.${NC}"
        return 0
    fi

    echo -e "${YELLOW}==> yay not found. Installing...${NC}"
    sudo pacman -S --needed --noconfirm git base-devel || return 1
    rm -rf /tmp/yay
    git clone https://aur.archlinux.org/yay.git /tmp/yay || return 1
    (cd /tmp/yay && makepkg -si --noconfirm) || return 1
    rm -rf /tmp/yay
}

install_packages() {
    local pkgs=("$@")
    local failed=()

    if (( ${#pkgs[@]} == 0 )); then
        return 0
    fi

    echo -e "${GREEN}==> Installing ${#pkgs[@]} package(s): ${pkgs[*]}${NC}"
    if yay -S --needed --noconfirm "${pkgs[@]}"; then
        echo -e "${GREEN}==> Packages installed successfully!${NC}"
        return 0
    fi

    echo -e "${YELLOW}==> Batch install failed. Falling back to individual installs...${NC}"
    local pkg
    for pkg in "${pkgs[@]}"; do
        echo -e "-> Installing ${pkg}..."
        if yay -S --needed --noconfirm "$pkg"; then
            echo -e "${GREEN}Installed: ${pkg}${NC}"
        else
            echo -e "${RED}Failed: ${pkg}${NC}"
            failed+=("$pkg")
        fi
    done

    if (( ${#failed[@]} > 0 )); then
        echo -e "\n${RED}==> Failed packages: ${failed[*]}${NC}"
        return 1
    fi
}

is_zram_configured() {
    [[ -n "${INSTALLED_PKGS[zram-generator]+x}" ]] \
        && cmp -s "${SCRIPT_DIR}/system/zram/etc/systemd/zram-generator.conf" /etc/systemd/zram-generator.conf 2>/dev/null \
        && cmp -s "${SCRIPT_DIR}/system/zram/etc/sysctl.d/99-zram.conf" /etc/sysctl.d/99-zram.conf 2>/dev/null \
        && systemctl is-active --quiet dev-zram0.swap 2>/dev/null
}

configure_zram() {
    local mode="$1"
    local zram_dir="${SCRIPT_DIR}/system/zram"

    if [[ ! -d "$zram_dir" ]]; then
        echo -e "${YELLOW}Warning: ${zram_dir} not found, skipping zram setup.${NC}"
        return 0
    fi

    if is_zram_configured; then
        echo -e "\n${GREEN}==> zram is already configured and active. Skipping.${NC}"
        return 0
    fi

    if [[ "$mode" == "interactive" ]]; then
        echo ""
        local answer=""
        read -r -p "Configure zram (compressed RAM swap)? [Y/n] " answer
        if [[ -n "$answer" && ! "$answer" =~ ^[yYsS]$ ]]; then
            return 0
        fi
    fi

    echo -e "\n${GREEN}==> Configuring zram...${NC}"
    sudo pacman -S --needed --noconfirm zram-generator || return 1
    sudo install -Dm644 "${zram_dir}/etc/systemd/zram-generator.conf" /etc/systemd/zram-generator.conf || return 1
    sudo install -Dm644 "${zram_dir}/etc/sysctl.d/99-zram.conf" /etc/sysctl.d/99-zram.conf || return 1

    sudo sysctl --system > /dev/null
    sudo systemctl daemon-reload
    sudo systemctl restart systemd-zram-setup@zram0.service
    sudo systemctl start dev-zram0.swap

    zramctl
    echo -e "${GREEN}==> zram configured!${NC}"
}

run_stow() {
    local mode="$1"

    if ! command -v stow &> /dev/null; then
        echo -e "${YELLOW}Warning: stow is not installed. Run './install.sh core' first.${NC}"
        return 1
    fi

    if [[ "$mode" == "interactive" ]]; then
        echo ""
        local answer=""
        read -r -p "Symlink dotfiles with stow (${STOW_PACKAGES[*]})? [Y/n] " answer
        if [[ -n "$answer" && ! "$answer" =~ ^[yYsS]$ ]]; then
            return 0
        fi
    fi

    echo -e "\n${GREEN}==> Symlinking dotfiles (${STOW_PACKAGES[*]})...${NC}"
    if stow -d "$SCRIPT_DIR" -t "$HOME" -R "${STOW_PACKAGES[@]}"; then
        echo -e "${GREEN}==> Dotfiles symlinked!${NC}"
    else
        echo -e "${RED}==> Stow failed (check for conflicting files in \$HOME).${NC}"
        return 1
    fi
}

configure_skel() {
    local mode="$1"
    local skel_dir="/etc/skel"
    local skel_dotfiles="${skel_dir}/.dotfiles"

    if ! command -v stow &> /dev/null; then
        echo -e "${YELLOW}Warning: stow is not installed. Run './install.sh core' first.${NC}"
        return 1
    fi

    if [[ "$mode" == "interactive" ]]; then
        echo ""
        local answer=""
        read -r -p "Install centralized .dotfiles template to ${skel_dotfiles} for new users? [Y/n] " answer
        if [[ -n "$answer" && ! "$answer" =~ ^[yYsS]$ ]]; then
            return 0
        fi
    fi

    echo -e "\n${GREEN}==> Updating ${skel_dotfiles} for new users...${NC}"
    sudo mkdir -p /usr/share/wallpapers

    # Unstow previous links if any
    if [[ -d "$skel_dotfiles" ]]; then
        sudo stow -d "$skel_dotfiles" -t "$skel_dir" -D "${STOW_PACKAGES[@]}" 2>/dev/null || true
    fi

    # Resolve origin URL as HTTPS so any user can run 'git pull' without SSH keys
    local remote_url
    remote_url="$(git -C "$SCRIPT_DIR" remote get-url origin 2>/dev/null || true)"
    if [[ "$remote_url" =~ ^git@([^:]+):(.+)$ ]]; then
        remote_url="https://${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"
    fi

    # Clone cleanly from the local repo (excludes untracked files like .zshrc.secrets)
    sudo rm -rf "$skel_dotfiles"
    if ! sudo git -c safe.directory="$SCRIPT_DIR" clone --quiet "$SCRIPT_DIR" "$skel_dotfiles"; then
        echo -e "${RED}==> Failed to clone repository into ${skel_dotfiles}.${NC}"
        return 1
    fi

    if [[ -n "$remote_url" ]]; then
        sudo git -C "$skel_dotfiles" remote set-url origin "$remote_url"
    fi

    # Remove default non-symlink skeleton files that would conflict with stow
    local target
    for target in "${skel_dir}/.bashrc" "${skel_dir}/.zshrc" "${skel_dir}/.gtkrc-2.0"; do
        if [[ -f "$target" && ! -L "$target" ]]; then
            sudo rm -f "$target"
        fi
    done

    if sudo stow -d "$skel_dotfiles" -t "$skel_dir" -R "${STOW_PACKAGES[@]}"; then
        echo -e "${GREEN}==> /etc/skel configured! New users will start with ~/.dotfiles ready.${NC}"
    else
        echo -e "${RED}==> Failed to stow dotfiles into ${skel_dir}.${NC}"
        return 1
    fi
}

get_default_wallpaper() {
    local lua_file="${SCRIPT_DIR}/hypr/.config/hypr/hyprland.lua"
    [[ -f "$lua_file" ]] || return 1
    sed -nE 's/^[[:space:]]*local[[:space:]]+wallpaper[[:space:]]*=[[:space:]]*"([^"]*)".*/\1/p' "$lua_file" | head -n1
}

install_wallpapers() {
    local src_dir="${SCRIPT_DIR}/system/wallpapers"
    local dst_dir="/usr/share/wallpapers"
    [[ -d "$src_dir" ]] || return 0

    local pending=()
    local file name
    for file in "${src_dir}"/*; do
        [[ -f "$file" ]] || continue
        name="$(basename "$file")"
        if ! cmp -s "$file" "${dst_dir}/${name}" 2>/dev/null; then
            pending+=("$file")
        fi
    done

    if (( ${#pending[@]} == 0 )); then
        return 0
    fi

    echo -e "\n${GREEN}==> Installing shared wallpapers to ${dst_dir}/...${NC}"
    sudo mkdir -p "$dst_dir"
    for file in "${pending[@]}"; do
        name="$(basename "$file")"
        sudo install -Dm644 "$file" "${dst_dir}/${name}"
        echo -e "  ${GREEN}Installed:${NC} ${name}"
    done
}

configure_sddm() {
    local mode="$1"
    local entry="${2:-}"
    local system_wallpaper_dir="/usr/share/wallpapers"
    local theme_repo="https://github.com/Keyitdev/sddm-astronaut-theme.git"
    local theme_path="/usr/share/sddm/themes/sddm-astronaut-theme"

    if [[ ! -d "${SCRIPT_DIR}/sddm" ]]; then
        echo -e "${YELLOW}Warning: sddm/ directory not found, skipping SDDM setup.${NC}"
        return 0
    fi

    if [[ "$mode" == "interactive" ]]; then
        echo ""
        local answer=""
        read -r -p "Configure SDDM theme and wallpaper? [Y/n] " answer
        if [[ -n "$answer" && ! "$answer" =~ ^[yYsS]$ ]]; then
            return 0
        fi
    fi

    if [[ -z "$entry" ]]; then
        entry="$(get_default_wallpaper || true)"
    fi

    if [[ "$mode" == "interactive" ]]; then
        local custom_entry=""
        read -r -p "SDDM wallpaper filename in ${system_wallpaper_dir}/ or path [${entry:-none}]: " custom_entry
        [[ -n "$custom_entry" ]] && entry="$custom_entry"
    fi

    sudo mkdir -p "$system_wallpaper_dir"

    local wallpaper_src=""
    if [[ -n "$entry" && "$entry" != "none" && "$entry" != "off" ]]; then
        if [[ "$entry" == "~/"* ]]; then
            wallpaper_src="${HOME}/${entry#\~/}"
        elif [[ "$entry" == */* ]]; then
            wallpaper_src="$entry"
        else
            wallpaper_src="${system_wallpaper_dir}/${entry}"
        fi
    fi

    if [[ -z "$wallpaper_src" || ! -f "$wallpaper_src" ]]; then
        echo -e "${YELLOW}Warning: wallpaper not found (${wallpaper_src:-none}). Skipping SDDM setup.${NC}"
        echo -e "${DIM}Place your wallpaper in ${system_wallpaper_dir}/ and run './install.sh --sddm <file>'.${NC}"
        return 0
    fi

    local wallpaper_name
    wallpaper_name="$(basename "$wallpaper_src")"

    echo -e "\n${GREEN}==> Configuring SDDM theme with '${wallpaper_name}'...${NC}"

    if [[ -d "$theme_path" ]]; then
        if [[ -d "${theme_path}/.git" ]]; then
            sudo git -C "$theme_path" pull
        else
            sudo rm -rf "$theme_path"
            sudo git clone "$theme_repo" "$theme_path"
        fi
    else
        sudo git clone "$theme_repo" "$theme_path"
    fi

    if [[ -d "${theme_path}/Fonts" ]]; then
        sudo cp -r "${theme_path}/Fonts/"* /usr/share/fonts/
        sudo fc-cache -fv > /dev/null
    fi

    sudo mkdir -p "${theme_path}/Themes" "${theme_path}/Backgrounds"
    sudo install -Dm644 "$wallpaper_src" "${theme_path}/Backgrounds/${wallpaper_name}"

    if [[ -f "${SCRIPT_DIR}/sddm/theme.conf" ]]; then
        sudo install -Dm644 "${SCRIPT_DIR}/sddm/theme.conf" "${theme_path}/Themes/theme.conf"
        sudo sed -i "s|^Background=.*|Background=\"Backgrounds/${wallpaper_name}\"|" "${theme_path}/Themes/theme.conf"

        if grep -q "^ConfigFile=" "${theme_path}/metadata.desktop"; then
            sudo sed -i 's|^ConfigFile=.*|ConfigFile=Themes/theme.conf|' "${theme_path}/metadata.desktop"
        else
            echo "ConfigFile=Themes/theme.conf" | sudo tee -a "${theme_path}/metadata.desktop" > /dev/null
        fi
    fi

    printf '[Theme]\nCurrent=sddm-astronaut-theme\n' | sudo tee /etc/sddm.conf > /dev/null
    sudo mkdir -p /etc/sddm.conf.d
    printf '[General]\nInputMethod=qtvirtualkeyboard\n' | sudo tee /etc/sddm.conf.d/virtualkbd.conf > /dev/null

    echo -e "${GREEN}==> SDDM configured!${NC}"
}

main() {
    local mode="interactive"
    local requested_cats=()
    local sddm_wallpaper=""

    while (( $# > 0 )); do
        case "$1" in
            -a|--all)
                mode="all"
                shift
                ;;
            -l|--list)
                mode="list"
                shift
                ;;
            -s|--stow)
                mode="stow"
                shift
                ;;
            --sddm)
                mode="sddm"
                if (( $# > 1 )) && [[ "$2" != -* ]]; then
                    sddm_wallpaper="$2"
                    shift 2
                else
                    shift
                fi
                ;;
            --skel)
                mode="skel"
                shift
                ;;
            -h|--help)
                print_usage
                exit 0
                ;;
            -*)
                echo -e "${RED}Invalid option: $1${NC}"
                print_usage
                exit 1
                ;;
            *)
                mode="selected"
                requested_cats+=("$1")
                shift
                ;;
        esac
    done

    if [[ "$mode" == "stow" ]]; then
        run_stow "$mode"
        exit $?
    fi

    if [[ "$mode" == "sddm" ]]; then
        install_wallpapers
        configure_sddm "$mode" "$sddm_wallpaper"
        exit $?
    fi

    if [[ "$mode" == "skel" ]]; then
        configure_skel "$mode"
        exit $?
    fi

    load_installed_packages
    parse_packages_file

    if [[ "$mode" == "list" ]]; then
        for cat in "${CATEGORIES[@]}"; do
            print_category "$cat"
        done
        echo ""
        exit 0
    fi

    local chosen_cats=()

    if [[ "$mode" == "all" ]]; then
        chosen_cats=("${CATEGORIES[@]}")
    elif [[ "$mode" == "selected" ]]; then
        for cat in "${requested_cats[@]}"; do
            if [[ -z "${CATEGORY_PKGS[$cat]+x}" ]]; then
                echo -e "${RED}Unknown category: '${cat}'${NC}"
                echo "Available categories: ${CATEGORIES[*]}"
                exit 1
            fi
            chosen_cats+=("$cat")
        done
    else
        echo -e "${GREEN}${BOLD}==> Dotfiles package setup${NC}"
        for cat in "${CATEGORIES[@]}"; do
            print_category "$cat"

            local pending_count=0
            local pkg
            while IFS= read -r pkg; do
                [[ -z "$pkg" ]] && continue
                [[ -z "${INSTALLED_PKGS[$pkg]+x}" ]] && ((pending_count++))
            done <<< "${CATEGORY_PKGS[$cat]}"

            if (( pending_count == 0 )); then
                echo -e "  ${DIM}All packages in [${cat}] are already installed. Skipping.${NC}"
                continue
            fi

            local answer=""
            read -r -p "Install [${cat}] (${pending_count} pending)? [Y/n] " answer
            if [[ -z "$answer" || "$answer" =~ ^[yYsS]$ ]]; then
                chosen_cats+=("$cat")
            fi
        done
    fi

    # Collect only packages not yet installed
    local to_install=()
    local cat pkg
    for cat in "${chosen_cats[@]}"; do
        while IFS= read -r pkg; do
            [[ -z "$pkg" ]] && continue
            if [[ -z "${INSTALLED_PKGS[$pkg]+x}" ]]; then
                to_install+=("$pkg")
            fi
        done <<< "${CATEGORY_PKGS[$cat]}"
    done

    if (( ${#to_install[@]} == 0 )); then
        echo -e "\n${GREEN}==> Nothing to install (all selected packages are already installed).${NC}"
    else
        echo ""
        ensure_yay || { echo -e "${RED}Failed to install yay.${NC}"; exit 1; }
        install_packages "${to_install[@]}"
    fi

    if [[ "$mode" == "interactive" || "$mode" == "all" ]]; then
        configure_zram "$mode"
        install_wallpapers
        configure_sddm "$mode"
        run_stow "$mode"
        configure_skel "$mode"
    fi

    echo -e "\n${GREEN}==> Setup complete!${NC}"
}

main "$@"
