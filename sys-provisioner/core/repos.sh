#!/usr/bin/env bash
# core/repos.sh - Configuração de fontes de pacotes e arquiteturas

setup_repositories() {
    local os_family="$1"

    case "$os_family" in
        debian)
            # Habilitar arquitetura de 32 bits para Wine/Steam
            dpkg --add-architecture i386

            # Garantir repositórios universe e multiverse (Ubuntu/Debian)
            if command -v add-apt-repository &>/dev/null; then
                add-apt-repository -y universe 2>/dev/null || true
                add-apt-repository -y multiverse 2>/dev/null || true
            fi
            apt-get update -y
            ;;

        arch)
            # Ativar repositório [multilib] no pacman.conf se comentado
            if grep -q "^#\[multilib\]" /etc/pacman.conf; then
                sed -i '/^#\[multilib\]/{s/^#//;n;s/^#//}' /etc/pacman.conf
                pacman -Syy --noconfirm
            fi
            ;;

        rhel)
            # EPEL e RPM Fusion (Free e Non-Free) para Fedora/RHEL
            if command -v dnf &>/dev/null; then
                dnf install -y epel-release 2>/dev/null || true
                if grep -qi "fedora" /etc/os-release; then
                    dnf install -y \
                        https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
                        https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm \
                        2>/dev/null || true
                fi
                dnf check-update -y || true
            fi
            ;;
    esac
}
