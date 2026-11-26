#!/usr/bin/env bash
# core/validator.sh - Smoke tests e auditoria de serviços

validate_module() {
    local module="$1"
    local status="PASS"
    local details=""

    case "$module" in
        flatpak)
            if command -v flatpak &>/dev/null; then
                details="Instalado ($(flatpak --version))"
            else
                status="FAIL"; details="Binário não localizado no PATH"
            fi
            ;;

        onlyoffice)
            if flatpak list | grep -q "org.onlyoffice.extra.DesktopEditors"; then
                details="Flatpak ID verificado e registado"
            else
                status="FAIL"; details="Aplicação ausente da lista flatpak"
            fi
            ;;

        gaming)
            local missing=()
            command -v steam &>/dev/null || missing+=("steam")
            command -v wine &>/dev/null || missing+=("wine")
            command -v gamemoded &>/dev/null || missing+=("gamemode")

            if [ ${#missing[@]} -eq 0 ]; then
                details="Steam, Wine e GameMode operacionais"
            else
                status="WARN"; details="Dependências ausentes: ${missing[*]}"
            fi
            ;;

        docker)
            if systemctl is-active --quiet docker; then
                local d_ver
                d_ver=$(docker --version | cut -d',' -f1)
                details="Daemon ativo ($d_ver)"
            else
                status="FAIL"; details="Serviço systemd inativo ou falho"
            fi
            ;;

        zabbix)
            if systemctl is-active --quiet zabbix-agent; then
                details="Serviço zabbix-agent em execução"
            else
                status="FAIL"; details="Agente inativo"
            fi
            ;;

        nagios)
            if systemctl is-active --quiet nrpe || systemctl is-active --quiet nagios-nrpe-server; then
                details="Daemon NRPE a responder localmente"
            else
                status="FAIL"; details="Daemon NRPE parado"
            fi
            ;;
    esac

    echo "$status|$module|$details"
}
