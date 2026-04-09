# Docker SOCKS5 Proxy — Erweiterte Konfiguration & Tipps

## Automatisches Starten bei Systemstart

### Linux (systemd)

Erstelle `/etc/systemd/system/docker-socks-proxy.service`:

```ini
[Unit]
Description=Docker SOCKS5 Proxy over SSH Tunnel
After=docker.service
Requires=docker.service

[Service]
Type=simple
User=ubuntu
WorkingDirectory=/home/ubuntu/proxy-over-ssh
ExecStart=/usr/bin/docker-compose up
ExecStop=/usr/bin/docker-compose down
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
```

Dann aktivieren:
```bash
sudo systemctl daemon-reload
sudo systemctl enable docker-socks-proxy
sudo systemctl start docker-socks-proxy
```

### Windows (Task Scheduler)

1. Task Scheduler öffnen
2. New → Basic Task
3. Name: "Docker SOCKS Proxy"
4. Trigger: "At startup"
5. Action: "Start a program"
   - Program: `C:\Windows\System32\wsl.exe` (wenn WSL nutzt)
   - Arguments: `-d Ubuntu bash -c "cd /path/to/proxy-over-ssh && docker-compose up -d"`

---

## Mehrere Hops gleichzeitig

Beispiel `docker-compose.yml` mit mehreren Proxy-Instanzen:

```yaml
version: '3.9'

services:
  socks-proxy-p01:
    build:
      context: .
      dockerfile: Dockerfile
    container_name: proxy-p01
    restart: unless-stopped
    ports:
      - "0.0.0.0:1080:1080"
    environment:
      TUNNEL_HOST: "tunnel.example.com"
      TUNNEL_PORT: "2201"
      HOP_USER: "p01"
      SSH_KEY_PATH: "/home/proxy/.ssh/id_rsa"
    volumes:
      - "/home/user/.ssh/tunnel_key:/home/proxy/.ssh/id_rsa:ro"
    networks:
      - proxy-network

  socks-proxy-p02:
    build:
      context: .
      dockerfile: Dockerfile
    container_name: proxy-p02
    restart: unless-stopped
    ports:
      - "0.0.0.0:1081:1080"  # Verschiedener Port!
    environment:
      TUNNEL_HOST: "tunnel.example.com"
      TUNNEL_PORT: "2201"
      HOP_USER: "p02"
      SSH_KEY_PATH: "/home/proxy/.ssh/id_rsa"
    volumes:
      - "/home/user/.ssh/tunnel_key:/home/proxy/.ssh/id_rsa:ro"
    networks:
      - proxy-network

  socks-proxy-p03:
    build:
      context: .
      dockerfile: Dockerfile
    container_name: proxy-p03
    restart: unless-stopped
    ports:
      - "0.0.0.0:1082:1080"  # Verschiedener Port!
    environment:
      TUNNEL_HOST: "tunnel.example.com"
      TUNNEL_PORT: "2201"
      HOP_USER: "p03"
      SSH_KEY_PATH: "/home/proxy/.ssh/id_rsa"
    volumes:
      - "/home/user/.ssh/tunnel_key:/home/proxy/.ssh/id_rsa:ro"
    networks:
      - proxy-network

networks:
  proxy-network:
    driver: bridge
```

Dann nutzen:
- Browser 1 → `127.0.0.1:1080` (p01)
- Browser 2 → `127.0.0.1:1081` (p02)
- Browser 3 → `127.0.0.1:1082` (p03)

---

## Privoxy Integration (HTTP Proxy)

Wenn du einen **HTTP Proxy** brauchst (nicht nur SOCKS):

Erweitere `Dockerfile`:

```dockerfile
FROM alpine:latest

RUN apk add --no-cache openssh-client autossh bash privoxy

# Privoxy Config: Listen on 8118, forward to SOCKS
RUN mkdir -p /home/proxy/.privoxy && \
    echo "listen-address 0.0.0.0:8118" > /home/proxy/.privoxy/config && \
    echo "forward-socks5 / 127.0.0.1:1080 ." >> /home/proxy/.privoxy/config

USER proxy
EXPOSE 1080 8118

CMD ["/bin/sh", "-c", "\
  privoxy /home/proxy/.privoxy/config & \
  autossh ... \
"]
```

Dann:
- SOCKS5: `127.0.0.1:1080`
- HTTP:   `127.0.0.1:8118`

---

## Monitoring & Logging

### Logs in Echtzeit anschauen

```bash
docker-compose logs -f
```

### Nur Proxy-Container
```bash
docker-compose logs -f socks-proxy
```

### Logs mit Timestamps
```bash
docker-compose logs -f --timestamps
```

### Logs speichern
```bash
docker-compose logs > proxy-logs.txt
```

### Docker-Inspektion

```bash
# Laufende Container
docker ps

# Alle Container (auch gestoppt)
docker ps -a

# Container-Details
docker inspect proxy-over-ssh

# Network-Details
docker network inspect proxy-over-ssh_proxy-network
```

---

## Performance Tuning

### SSH Keepalive Einstellungen

In `docker-compose.yml`:

```yaml
environment:
  SSH_OPTS: "-o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ConnectTimeout=10"
```

### Erhöhe ulimits (für viele Connections)

```yaml
ulimits:
  nofile:
    soft: 65536
    hard: 65536
```

### CPU / Memory Limits

```yaml
resources:
  limits:
    cpus: '1'
    memory: 256M
  reservations:
    cpus: '0.5'
    memory: 128M
```

---

## Sicherheit: Firewall-Regeln

### UFW (Ubuntu)

```bash
# Nur lokales Netzwerk (192.168.1.0/24)
sudo ufw allow from 192.168.1.0/24 to any port 1080

# Spezifischer Host
sudo ufw allow from 192.168.1.50 to any port 1080

# Status
sudo ufw status numbered
```

### iptables

```bash
# Nur LAN zulassen
sudo iptables -A INPUT -i eth0 -p tcp --dport 1080 -s 192.168.1.0/24 -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 1080 -j DROP
```

### Docker Netzwerk-Isolation

Benutze separates Netzwerk (nicht `host`):

```yaml
networks:
  proxy-network:
    driver: bridge
    ipam:
      config:
        - subnet: 172.20.0.0/16
```

---

## Testing & Troubleshooting

### Test: Ist Proxy erreichbar?

```bash
# Lokal
nc -zv 127.0.0.1 1080

# Von anderem Host im Netzwerk
nc -zv 192.168.1.50 1080
```

### Test: Funktioniert SSH-Tunnel?

```bash
docker-compose exec socks-proxy bash
# Darin:
ps aux | grep autossh
ip addr show
curl -x socks5://127.0.0.1:1080 https://ifconfig.me
```

### Test: Proxy im Browser

In Firefox Console (F12):
```javascript
// Prüfe ob über Proxy läuft
fetch('https://ifconfig.me/ip')
  .then(r => r.text())
  .then(console.log)
```

Falls die IP dem `hop` entspricht → Alles OK!

---

## Häufig Probleme

| Problem | Ursache | Lösung |
|---------|---------|--------|
| Container startet, disconnected sofort | SSH-Auth-Fehler | Prüfe SSH-Key und TUNNEL_USER |
| Proxy Time Out | Firewall blockiert 1080 | UFW/iptables Rules |
| Langsam | Schlechte SSH Connection | `ServerAliveInterval` erhöhen |
| Viele "reconnect" Logs | Fragile SSH | Backup SSH-Verbindung oder Netzwerk prüfen |
| "Address already in use" | Port 1080 bereits belegt | `docker-compose down` oder anderen Port nutzen |

---

## Debugging: Full Logs mit SSH-Verbose

Für SSH-Debug, ändere CMD in `Dockerfile`:

```dockerfile
CMD ["/bin/bash", "-c", "\
  autossh \
    -M 0 \
    -vvv \
    -N \
    -D 0.0.0.0:1080 \
    ... \
"]
```

Dann `docker-compose logs -f` anschauen.

---

## Weitere Ressourcen

- [autossh Dokumentation](https://www.harding.motd.ca/autossh/)
- [SSH Manual](https://man.openbsd.org/ssh)
- [Docker Compose Reference](https://docs.docker.com/compose/compose-file/)
- [SOCKS5 RFC 1928](https://tools.ietf.org/html/rfc1928)
