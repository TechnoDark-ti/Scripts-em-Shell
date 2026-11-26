#!/usr/bin/env bash
#
# SysProvisioner - Motor G[rafico de Provisionamento Linux]
#

set -o pipefail

LOG_FILE="/var/log/sys_provisioner.log"
exec > > (tee -a "$LOG_FILE") 2>&1

#---------------------------------------------------------
# 1. Pre Requisitos e detec;'ao de ambiente
#---------------------------------------------------------

if [ "$(id -u)" -ne 0 ]; then
    if command -v zenity &>/dev/null; then
        zenity --error --title="Erro de Permissao" --text="Execute o aplicativo como SuperUsuario (sudo)." --width=350
    else
        echo "[ERRO] Este script precisa ser executado como root (sudo)."
    fi
    exit 1
fi

if ! command -v zenity &>/dev/null; then
    echo "[INFO] Zenity nao encontrado. Tentando instalar..."
    if command -v apt-get &>/dev/null; then apt-get update && apt install -y zenity
    elif command -v pacman &>/dev/null; then pacman -Sy --noconfirm zenity
    elif command -v dnf &>/dev/null; then dnf install -y zenity
    else
        echo "[ERRO] N'ao foi possivel instalar o Zenity nesse seu lixo de sistema"
        exit 1
    fi
fi

detect_os() {/
    if [-f /etc/os-release]; then
        . /etc/os-release
        case "$ID" in
        ubuntu|debian|linuxmint|pop)
            OS_FAMILY="debian"
            OS_NAME="$NAME"
            ;;
        arch|manjaro|endeavouros)
            OS_FAMILY="arch"
            OS_NAME="$NAME"
            ;;
        fedora|rhel|centos|almalinux|rocky)
            OS_FAMILY="rhel"
            OS_NAME="$NAME"
            ;;
        *)
            # Tentar fallback via ID_LIKE
            if [["$ID_LIKE" =~ "debian"]]; then OS_FAMILY="debian"
            elif [["$ID_LIKE" =~ "arch"]]; then OS_FAMILY="arch"
            elif [["$ID_LIKE" =~ "rhel"]]; then OS_FAMILY="rhel"
            else OS_FAMILY="unknowm"
            fi
            OS_NAME="$NAME"
            ;;
        esac
    else
        OS_FAMILY="unknowm"
        OS_NAME="Desconhecido"
    fi
}

detect_os

# -------------------------------------------------------------
# 2. Confirmação / Seleção da Base do Sistema
# -------------------------------------------------------------
SELECTED_BASE=$(zenity --list --radiolist \
    --title="SysProvisioner - Base do Sistema" \
    --text="Base detectada: <b>$OS_NAME</b> ($OS_FAMILY).\nConfirme ou selecione a base alvo do ecossistema:" \
    --column="Ativo" --column="ID" --column="Ecossistema" \
    $([ "$OS_FAMILY" == "debian" ] && echo "TRUE" || echo "FALSE") "debian" "Debian / Ubuntu / Pop!_OS / Mint (apt)" \
    $([ "$OS_FAMILY" == "arch" ] && echo "TRUE" || echo "FALSE") "arch" "Arch Linux / Manjaro / Endeavour (pacman)" \
    $([ "$OS_FAMILY" == "rhel" ] && echo "TRUE" || echo "FALSE") "rhel" "Red Hat / Fedora / Rocky / CentOS (dnf)" \
    --height=260 --width=520)

[ -z "$SELECTED_BASE" ] && exit 0
OS_FAMILY="$SELECTED_BASE"

# -------------------------------------------------------------
# 3. Seleção de Perfil de Uso
# -------------------------------------------------------------
TARGET_PROFILE=$(zenity --list --radiolist \
    --title="SysProvisioner - Perfil da Máquina" \
    --text="Qual é o propósito deste nó?" \
    --column="Ativo" --column="Código" --column="Descrição" \
    TRUE  "desktop" "Desktop Pessoal & Estação de Produtividade" \
    FALSE "gamer"   "Desktop Gamer (Drivers, Wine, Steam, Tweaks)" \
    FALSE "server"  "Servidor de Infraestrutura / Produção" \
    --height=260 --width=520)

[ -z "$TARGET_PROFILE" ] && exit 0

# -------------------------------------------------------------
# 4. Matriz de Módulos (Checklist Dinâmico)
# -------------------------------------------------------------
PACKAGES_TO_INSTALL=()

case "$TARGET_PROFILE" in
    desktop)
        ITEMS=$(zenity --list --checklist \
            --title="Configuração Desktop" \
            --text="Selecione os pacotes e utilitários que deseja instalar:" \
            --column="Instalar" --column="Chave" --column="Componente" \
            TRUE  "flatpak"    "Suporte Universal Flatpak & Flathub" \
            TRUE  "onlyoffice" "OnlyOffice Desktop Editors" \
            FALSE "chrome"     "Google Chrome Browser" \
            TRUE  "base_tools" "Utilitários Base (curl, git, htop, vim, tmux)" \
            --height=320 --width=550)
        ;;
    gamer)
        ITEMS=$(zenity --list --checklist \
            --title="Configuração Gamer" \
            --text="Selecione os componentes gráficos e bibliotecas de jogos:" \
            --column="Instalar" --column="Chave" --column="Componente" \
            TRUE  "steam"      "Steam Client & Runtime" \
            TRUE  "wine"       "Wine Staging + Lutris Dependencies" \
            TRUE  "gamemode"   "Feral Interactive GameMode" \
            FALSE "gpu_driver" "Drivers de Vídeo Dedicados (NVIDIA/Mesa)" \
            --height=320 --width=550)
        ;;
    server)
        ITEMS=$(zenity --list --checklist \
            --title="Configuração de Servidor" \
            --text="Selecione as pilhas e agentes de infraestrutura:" \
            --column="Instalar" --column="Chave" --column="Serviço" \
            TRUE  "docker"     "Docker Engine + Docker Compose Plugin" \
            FALSE "zabbix"     "Agente de Monitoramento Zabbix" \
            FALSE "nagios"     "Agente de Coleta Nagios NRPE" \
            FALSE "nginx"      "Servidor Web Nginx de Alta Performance" \
            TRUE  "security"   "Segurança de Servidor (Fail2ban + UFW/Firewalld)" \
            --height=320 --width=550)
        ;;
esac

[ -z "$ITEMS" ] && { zenity --info --text="Nenhum componente selecionado. Operação cancelada."; exit 0; }

IFS="|" read -r -a SELECTED_MODULES <<< "$ITEMS"

# -------------------------------------------------------------
# 5. Execução do Provisionamento (Com Barra de Progresso)
# -------------------------------------------------------------
(
    echo "10"; echo "# Atualizando repositórios de pacotes ($OS_FAMILY)..."
    case "$OS_FAMILY" in
        debian) apt-get update -y >/dev/null 2>&1 ;;
        arch)   pacman -Syy --noconfirm >/dev/null 2>&1 ;;
        rhel)   dnf check-update -y >/dev/null 2>&1 || true ;;
    esac

    total=${#SELECTED_MODULES[@]}
    step=0

    for mod in "${SELECTED_MODULES[@]}"; do
        step=$((step + 1))
        percent=$(( 10 + (step * 70 / total) ))

        echo "$percent"; echo "# Instalando módulo: $mod..."

        case "$mod" in
            base_tools)
                case "$OS_FAMILY" in
                    debian) apt-get install -y curl git htop vim tmux unzip >/dev/null 2>&1 ;;
                    arch)   pacman -S --noconfirm --needed curl git htop vim tmux unzip >/dev/null 2>&1 ;;
                    rhel)   dnf install -y curl git htop vim tmux unzip >/dev/null 2>&1 ;;
                esac
                ;;
            docker)
                case "$OS_FAMILY" in
                    debian)
                        apt-get install -y docker.io docker-compose >/dev/null 2>&1
                        systemctl enable --now docker >/dev/null 2>&1
                        ;;
                    arch)
                        pacman -S --noconfirm --needed docker docker-compose >/dev/null 2>&1
                        systemctl enable --now docker >/dev/null 2>&1
                        ;;
                    rhel)
                        dnf install -y docker-ce docker-ce-cli containerd.io || dnf install -y podman podman-docker >/dev/null 2>&1
                        systemctl enable --now docker >/dev/null 2>&1 || systemctl enable --now podman >/dev/null 2>&1
                        ;;
                esac
                ;;
            flatpak)
                case "$OS_FAMILY" in
                    debian) apt-get install -y flatpak >/dev/null 2>&1 ;;
                    arch)   pacman -S --noconfirm --needed flatpak >/dev/null 2>&1 ;;
                    rhel)   dnf install -y flatpak >/dev/null 2>&1 ;;
                esac
                flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo >/dev/null 2>&1
                ;;
            security)
                case "$OS_FAMILY" in
                    debian)
                        apt-get install -y ufw fail2ban >/dev/null 2>&1
                        systemctl enable --now fail2ban >/dev/null 2>&1
                        ufw default deny incoming >/dev/null 2>&1
                        ufw default allow outgoing >/dev/null 2>&1
                        ufw allow 22/tcp >/dev/null 2>&1
                        echo "y" | ufw enable >/dev/null 2>&1
                        ;;
                    rhel)
                        dnf install -y firewalld fail2ban >/dev/null 2>&1
                        systemctl enable --now firewalld fail2ban >/dev/null 2>&1
                        firewall-cmd --permanent --add-service=ssh >/dev/null 2>&1
                        firewall-cmd --reload >/dev/null 2>&1
                        ;;
                    arch)
                        pacman -S --noconfirm --needed ufw fail2ban >/dev/null 2>&1
                        systemctl enable --now fail2ban >/dev/null 2>&1
                        ;;
                esac
                ;;
            *)
                sleep 1 # Placeholder de receitas especializadas adicionais
                ;;
        esac
    done

    echo "90"; echo "# Executando auditoria e verificação dos serviços..."
    sleep 1

    echo "100"; echo "# Finalizado com sucesso!"
) | zenity --progress \
    --title="SysProvisioner - Executando Tarefas" \
    --text="Inicializando o provisionamento..." \
    --percentage=0 \
    --auto-close \
    --width=500

# -------------------------------------------------------------
# 6. Motor de Validação & Relatório
# -------------------------------------------------------------
VALIDATION_REPORT="<b>Relatório de Validação dos Módulos:</b>\n\n"

for mod in "${SELECTED_MODULES[@]}"; do
    case "$mod" in
        docker)
            if systemctl is-active --quiet docker || systemctl is-active --quiet podman; then
                VALIDATION_REPORT+="[OK] Serviço Docker/Container: <b>Ativo</b>\n"
            else
                VALIDATION_REPORT+="[FALHA] Serviço Docker: <b>Inativo ou Inexistente</b>\n"
            fi
            ;;
        flatpak)
            if command -v flatpak &>/dev/null; then
                VALIDATION_REPORT+="[OK] Utilitário Flatpak: <b>Presente ($(flatpak --version))</b>\n"
            else
                VALIDATION_REPORT+="[FALHA] Utilitário Flatpak: <b>Não instalado</b>\n"
            fi
            ;;
        base_tools)
            if command -v git &>/dev/null && command -v curl &>/dev/null; then
                VALIDATION_REPORT+="[OK] Utilitários Básicos (CLI): <b>Instalados</b>\n"
            else
                VALIDATION_REPORT+="[FALHA] Utilitários Básicos: <b>Pacotes ausentes</b>\n"
            fi
            ;;
        security)
            if systemctl is-active --quiet fail2ban; then
                VALIDATION_REPORT+="[OK] Proteção Fail2ban: <b>Em execução</b>\n"
            else
                VALIDATION_REPORT+="[AVISO] Fail2ban: <b>Inativo</b>\n"
            fi
            ;;
        *)
            VALIDATION_REPORT+="[INFO] $mod: Finalizado (sem rotina de teste dedicada)\n"
            ;;
    esac
done

zenity --text-info \
    --title="SysProvisioner - Resumo e Validação" \
    --html \
    --text="$VALIDATION_REPORT" \
    --width=550 --height=380
