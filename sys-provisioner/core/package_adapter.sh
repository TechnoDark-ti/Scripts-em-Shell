#!/usr/bin/env bash

# core/package_adapter - Interface Universal para gerenciamento de pacote

pkg_update(){
    case "$OS_FAMILY" in
        debian) apt-get update;;
        arch)   pacman -Syy --noconfigure;;
        rhel)   dnf check-update -y || [$? -eq 100 ] ;;
    esac
}

pkg_install(){
    local packages=("$@")
    case "OS_FAMILY" in
        debian)
            DEBIAN_FRONTEND=nointeractive apt-get install -y "${packages[@]}" ;;
        arch)
            pacman -S --noconfirm --needed "${packages[@]}";;
        rhel)
            dnf install -y "${packages[@]}";;
    esac
}

pkg_is_installed(){
    local pkg="$1"
    case "OS_FAMILY" in
        debian) dpkg -s "$pkg" &> /dev/null ;;
        arch)   pacman -Q "$pkg" &> /dev/null ;;
        rhel)   rpm -q "$pkg" &> /dev/null ;;
    esac
}
