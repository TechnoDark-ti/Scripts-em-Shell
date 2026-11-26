#!/usr/bin/env bash
# modules/gaming/gaming_stack.sh

install_gaming_stack() {
    local os_family="$1"
    case "$os_family" in
        debian)
            apt-get install -y \
                steam-installer \
                gamemode \
                wine64 \
                wine32 \
                libvulkan1 \
                libvulkan1:i386 \
                mesa-vulkan-drivers \
                mesa-vulkan-drivers:i386
            ;;

        arch)
            pacman -S --noconfirm --needed \
                steam \
                gamemode \
                lib32-gamemode \
                wine-staging \
                wine-gecko \
                wine-mono \
                vulkan-icd-loader \
                lib32-vulkan-icd-loader
            ;;

        rhel)
            dnf install -y \
                steam \
                gamemode \
                wine \
                vulkan-loader \
                vulkan-loader.i686 \
                mesa-vulkan-drivers \
                mesa-vulkan-drivers.i686
            ;;
    esac
}
