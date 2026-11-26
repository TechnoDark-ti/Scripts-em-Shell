#!/usr/bin/env bash
# modules/desktop/desktop_apps.sh

install_flatpak_flathub() {
    local os_family="$1"
    case "$os_family" in
        debian) apt-get install -y flatpak gnome-software-plugin-flatpak ;;
        arch)   pacman -S --noconfirm --needed flatpak ;;
        rhel)   dnf install -y flatpak ;;
    esac
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
}

install_onlyoffice() {
    local os_family="$1"
    # Prioriza a distribuição estável via Flatpak para consistência multi-distro
    if ! command -v flatpak &>/dev/null; then
        install_flatpak_flathub "$os_family"
    fi
    flatpak install -y flathub org.onlyoffice.extra.DesktopEditors
}
