#!/usr/bin/env bash
# modules/server/monitoring.sh

install_zabbix_agent() {
    local os_family="$1"
    local server_ip="${2:-127.0.0.1}"

    case "$os_family" in
        debian)
            apt-get install -y zabbix-agent
            ;;
        arch)
            pacman -S --noconfirm --needed zabbix-agent
            ;;
        rhel)
            dnf install -y zabbix-agent
            ;;
    esac

    # Configuração dinâmica de direcionamento do agente
    if [ -f /etc/zabbix/zabbix_agentd.conf ]; then
        sed -i "s/^Server=127.0.0.1/Server=$server_ip/" /etc/zabbix/zabbix_agentd.conf
        sed -i "s/^ServerActive=127.0.0.1/ServerActive=$server_ip/" /etc/zabbix/zabbix_agentd.conf
        sed -i "s/^Hostname=Zabbix server/Hostname=$(hostname)/" /etc/zabbix/zabbix_agentd.conf
    fi

    systemctl enable --now zabbix-agent
}

install_nagios_nrpe() {
    local os_family="$1"
    local allowed_hosts="${2:-127.0.0.1}"

    case "$os_family" in
        debian)
            apt-get install -y nagios-nrpe-server monitoring-plugins
            local cfg="/etc/nagios/nrpe.cfg"
            local svc="nagios-nrpe-server"
            ;;
        arch)
            pacman -S --noconfirm --needed nrpe monitoring-plugins
            local cfg="/etc/nrpe/nrpe.cfg"
            local svc="nrpe"
            ;;
        rhel)
            dnf install -y nrpe nagios-plugins-all
            local cfg="/etc/nagios/nrpe.cfg"
            local svc="nrpe"
            ;;
    esac

    if [ -f "$cfg" ]; then
        sed -i "s/^allowed_hosts=127.0.0.1/allowed_hosts=127.0.0.1,$allowed_hosts/" "$cfg"
    fi

    systemctl enable --now "$svc"
}
