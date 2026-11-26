#!/usr/bin/env bash
# sys_provisioner.sh - Ponto de entrada com orquestração gráfica Zenity

set -euo pipefail

CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Carregamento dos módulos auxiliares
source "$CURRENT_DIR/core/repos.sh"
source "$CURRENT_DIR/core/validator.sh"
source "$CURRENT_DIR/modules/desktop/desktop_apps.sh"
source "$CURRENT_DIR/modules/gaming/gaming_stack.sh"
source "$CURRENT_DIR/modules/server/docker.sh"
source "$CURRENT_DIR/modules/server/monitoring.sh"

# Exporta o barramento da sessão do usuário real para o processo sudo
if [ -n "$SUDO_UID"; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$SUDO_UID/bus"
fi


# 1. Validação de Privilégios
if [ "$(id -u)" -ne 0 ]; then
    zenity --error --title="Acesso Negado" --text="O provisionador exige privilégios de root.\nExecute: sudo $0" --width=350
    exit 1
fi

# 2. Reconhecimento de SO
OS_FAMILY="unknown"
if [ -f /etc/os-release ]; then
    . /etc/os-release
    case "$ID" in
        ubuntu|debian|pop|linuxmint) OS_FAMILY="debian" ;;
        arch|manjaro|endeavouros)     OS_FAMILY="arch" ;;
        fedora|rhel|centos|rocky)    OS_FAMILY="rhel" ;;
        *)
            [[ "$ID_LIKE" =~ "debian" ]] && OS_FAMILY="debian"
            [[ "$ID_LIKE" =~ "arch" ]]   && OS_FAMILY="arch"
            [[ "$ID_LIKE" =~ "rhel"|"fedora" ]] && OS_FAMILY="rhel"
            ;;
    esac
fi

# 3. Confirmação da Base do Sistema Operativo
OS_FAMILY=$(zenity --list --radiolist \
    --title="SysProvisioner - Configuração da Distribuição" \
    --text="Identificamos: <b>$PRETTY_NAME</b>\nConfirme a família da distribuição para os repositórios:" \
    --column="Ativo" --column="Código" --column="Ecossistema Suportado" \
    $([ "$OS_FAMILY" = "debian" ] && echo "TRUE" || echo "FALSE") "debian" "Debian / Ubuntu / Pop!_OS / Linux Mint" \
    $([ "$OS_FAMILY" = "arch" ]   && echo "TRUE" || echo "FALSE") "arch"   "Arch Linux / Manjaro / EndeavourOS" \
    $([ "$OS_FAMILY" = "rhel" ]   && echo "TRUE" || echo "FALSE") "rhel"   "Red Hat Enterprise Linux / Fedora / CentOS" \
    --height=270 --width=520)
[ -z "$OS_FAMILY" ] && exit 0

# 4. Seleção de Pacotes Globais (Desktop, Gaming e Servidor)
SELECTED=$(zenity --list --checklist \
    --title="SysProvisioner - Matriz de Provisionamento" \
    --text="Selecione as pilhas a instalar no sistema:" \
    --column="Instalar" --column="ID" --column="Componente" --column="Alvo" \
    FALSE "docker"     "Docker Engine + Plugins Compose"         "Servidor" \
    FALSE "zabbix"     "Agente Zabbix (Monitorização)"          "Servidor" \
    FALSE "nagios"     "Daemon Nagios NRPE"                      "Servidor" \
    FALSE "flatpak"    "Ambiente Flatpak & Repositório Flathub"  "Desktop" \
    FALSE "onlyoffice" "Suite OnlyOffice Desktop Editors"        "Desktop" \
    FALSE "gaming"     "Steam, Wine Staging, GameMode, Vulkan"   "Gaming" \
    --height=360 --width=620)
[ -z "$SELECTED" ] && exit 0

IFS="|" read -r -a RUN_LIST <<< "$SELECTED"

# 5. Parâmetros Adicionais Dinâmicos
MONITOR_IP="127.0.0.1"
for item in "${RUN_LIST[@]}"; do
    if [ "$item" = "zabbix" ] || [ "$item" = "nagios" ]; then
        MONITOR_IP=$(zenity --entry \
            --title="Configuração de Rede" \
            --text="Endereço IP do servidor central de monitorização (Zabbix/Nagios):" \
            --entry-text "192.168.1.100" --width=450)
        break
    fi
done

# 6. Pipeline de Execução com Barra de Progresso
(
    echo "5"; echo "# A configurar repositórios base e arquiteturas..."
    setup_repositories "$OS_FAMILY"

    total=${#RUN_LIST[@]}
    idx=0

    for mod in "${RUN_LIST[@]}"; do
        idx=$((idx + 1))
        perc=$(( 5 + (idx * 80 / total) ))

        echo "$perc"; echo "# A provisionar: $mod..."

        case "$mod" in
            flatpak)    install_flatpak_flathub "$OS_FAMILY" ;;
            onlyoffice) install_onlyoffice "$OS_FAMILY" ;;
            gaming)     install_gaming_stack "$OS_FAMILY" ;;
            docker)     install_docker_engine "$OS_FAMILY" ;;
            zabbix)     install_zabbix_agent "$OS_FAMILY" "$MONITOR_IP" ;;
            nagios)     install_nagios_nrpe "$OS_FAMILY" "$MONITOR_IP" ;;
        esac
    done

    echo "95"; echo "# A realizar auditoria e smoke tests..."
    sleep 1
    echo "100"; echo "# Processo concluído."
) | zenity --progress \
    --title="SysProvisioner" \
    --percentage=0 \
    --auto-close \
    --width=520

# 7. Apresentação do Relatório de Auditoria
REPORT_HTML="<h3>Relatório de Validação dos Serviços</h3><table border='1' cellpadding='5' cellspacing='0' style='border-collapse:collapse; width:100%;'>"
REPORT_HTML+="<tr bgcolor='#dddddd'><th>Estado</th><th>Módulo</th><th>Diagnóstico Técnico</th></tr>"

for mod in "${RUN_LIST[@]}"; do
    IFS="|" read -r st mod_id info <<< "$(validate_module "$mod")"

    case "$st" in
        PASS) color="#28a745"; text_color="#ffffff" ;;
        WARN) color="#ffc107"; text_color="#000000" ;;
        FAIL) color="#dc3545"; text_color="#ffffff" ;;
    esac

    REPORT_HTML+="<tr><td bgcolor='$color' align='center'><font color='$text_color'><b>$st</b></font></td><td>$mod_id</td><td>$info</td></tr>"
done

REPORT_HTML+="</table>"

zenity --text-info \
    --title="SysProvisioner - Auditoria Final" \
    --html \
    --text="$REPORT_HTML" \
    --width=620 --height=400
