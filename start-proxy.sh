#!/bin/bash

# Docker SOCKS Proxy Launcher für Linux/macOS

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
TUNNEL_PORT="2201"
HOP_USER="p01"
ACTION="up"

show_usage() {
    cat << EOF
Usage: ./start-proxy.sh -h <host> -k <key-path> [-u <hop-user>] [-p <port>] [-a <action>]

Required Arguments:
  -h, --host       SSH tunnel server hostname or IP
  -k, --key        Path to SSH private key

Optional Arguments:
  -u, --user       Exit participant (default: p01)
  -p, --port       SSH tunnel port (default: 2201)
  -a, --action     Action: 'up', 'down', 'restart', 'status' (default: up)
  --help          Show this help message

Examples:
  ./start-proxy.sh -h tunnel.example.com -k ~/.ssh/tunnel_key
  ./start-proxy.sh -h 192.168.1.100 -k ~/.ssh/id_rsa -u p02 -a up
  ./start-proxy.sh -a down
EOF
}

log_info() {
    echo -e "${BLUE}[*]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[+]${NC} $1"
}

log_error() {
    echo -e "${RED}[!]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[!]${NC} $1"
}

check_docker() {
    log_info "Überprüfe Docker Installation..."
    if ! command -v docker &> /dev/null; then
        log_error "Docker ist nicht installiert"
        log_error "Bitte Docker installieren: https://docs.docker.com/get-docker/"
        exit 1
    fi
    
    if ! command -v docker-compose &> /dev/null; then
        log_error "docker-compose ist nicht installiert"
        exit 1
    fi
    
    local version=$(docker --version)
    log_success "Docker gefunden: $version"
}

validate_inputs() {
    if [ -z "$TUNNEL_HOST" ]; then
        log_error "-h/--host erforderlich"
        show_usage
        exit 1
    fi
    
    if [ -z "$SSH_KEY_PATH" ]; then
        log_error "-k/--key erforderlich"
        show_usage
        exit 1
    fi
    
    if [ ! -f "$SSH_KEY_PATH" ]; then
        log_error "SSH-Schlüssel nicht gefunden: $SSH_KEY_PATH"
        exit 1
    fi
    
    # Check SSH key permissions
    local perms=$(stat -c %a "$SSH_KEY_PATH" 2>/dev/null || stat -f %A "$SSH_KEY_PATH" 2>/dev/null)
    if [ "$perms" != "600" ] && [ "$perms" != "644" ]; then
        log_warn "SSH-Schlüssel hat Permissions: $perms (sollte 600 sein)"
        log_info "Versuche Permissions zu korrigieren..."
        chmod 600 "$SSH_KEY_PATH" || log_warn "Konnte Permissions nicht ändern"
    fi
    
    log_success "Eingaben validiert"
}

create_env_file() {
    log_info "Erstelle .env Datei..."
    
    # Resolve absolute path
    local abs_key_path=$(cd "$(dirname "$SSH_KEY_PATH")" && pwd)/$(basename "$SSH_KEY_PATH")
    
    cat > .env << EOF
TUNNEL_HOST=$TUNNEL_HOST
TUNNEL_PORT=$TUNNEL_PORT
TUNNEL_USER=tunnel
HOP_USER=$HOP_USER
SSH_KEY_PATH=$abs_key_path
EOF
    
    log_success ".env erstellt"
}

start_proxy() {
    log_info "Starte SOCKS Proxy Container..."
    
    if docker-compose up -d; then
        log_success "Container erfolgreich gestartet"
        sleep 2
        
        echo ""
        echo -e "${GREEN}=== PROXY KONFIGURATION ===${NC}"
        echo -e "${GREEN}  Proxy Host:  127.0.0.1${NC}"
        echo -e "${GREEN}  Proxy Port:  1080${NC}"
        echo -e "${GREEN}  Proxy Type:  SOCKS5${NC}"
        echo -e "${GREEN}  Exit Hop:    $HOP_USER${NC}"
        echo ""
        echo -e "${BLUE}Browser-Konfiguration:${NC}"
        echo "  Firefox: Einstellungen > Netzwerk > Proxy: 127.0.0.1:1080 (SOCKS5, DNS aktivieren)"
        echo "  Chrome:  Mit Erweiterung (FoxyProxy/SwitchyOmega): 127.0.0.1:1080 (SOCKS5)"
        echo ""
        echo -e "${BLUE}Logs anschauen:${NC}"
        echo "  docker-compose logs -f"
    else
        log_error "Fehler beim Starten des Containers"
        exit 1
    fi
}

stop_proxy() {
    log_info "Stoppe SOCKS Proxy Container..."
    docker-compose down
    log_success "Container gestoppt"
}

restart_proxy() {
    log_info "Starte Proxy neu..."
    docker-compose restart
    log_success "Container neu gestartet"
}

show_status() {
    log_info "Container Status:"
    docker-compose ps
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--host)
            TUNNEL_HOST="$2"
            shift 2
            ;;
        -k|--key)
            SSH_KEY_PATH="$2"
            shift 2
            ;;
        -u|--user)
            HOP_USER="$2"
            shift 2
            ;;
        -p|--port)
            TUNNEL_PORT="$2"
            shift 2
            ;;
        -a|--action)
            ACTION="$2"
            shift 2
            ;;
        --help)
            show_usage
            exit 0
            ;;
        *)
            log_error "Unbekanntes Argument: $1"
            show_usage
            exit 1
            ;;
    esac
done

# Main execution
if [ "$ACTION" != "down" ] && [ "$ACTION" != "status" ]; then
    check_docker
    validate_inputs
    create_env_file
fi

case "$ACTION" in
    up)
        start_proxy
        ;;
    down)
        stop_proxy
        ;;
    restart)
        restart_proxy
        ;;
    status)
        show_status
        ;;
    *)
        log_error "Unbekannte Action: $ACTION"
        show_usage
        exit 1
        ;;
esac
