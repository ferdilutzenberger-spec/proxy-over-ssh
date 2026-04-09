# Docker SOCKS5 Proxy über SSH Tunnel

Ein Docker-Container, der einen SOCKS5-Proxy bereitstellt, der über das `ssh-auto-tunnel` Setup alle Verbindungen durch einen bestimmten Remote-Hop leitet. **Alle Computer im Netzwerk können den Proxy nutzen**, indem sie einfach `<container-host>:1080` als SOCKS5-Proxy konfigurieren.

---

## Features

✅ **SOCKS5 Proxy** — Für Browser und andere Anwendungen  
✅ **Automatische SSH-Tunnel** — Über `ssh-auto-tunnel` zu beliebigen Hops  
✅ **Netzwerk-weit erreichbar** — Alle im LAN können ihn nutzen  
✅ **Auto-Reconnect** — `autossh` mit Monitoring  
✅ **Einfaches Deployment** — Docker Compose, ein Befehl  
✅ **Hop-Auswahl** — Lege fest, über welchen Teilnehmer (p01, p02, ...) du austrittst  

---

## Voraussetzungen

1. **Docker** und **Docker Compose** installiert
2. **SSH-Zugang** zu einem `ssh-auto-tunnel`-Server
3. **SSH-Schlüssel** für die Authentifizierung
4. (Optional) **Linux/Mac** für das Bash-Script; **Windows** nutzt PowerShell-Version

---

## Schnellstart

### 1. Repository klonen und Setup konfigurieren

```bash
git clone https://github.com/ferdilutzenberger-spec/proxy-over-ssh.git
cd proxy-over-ssh
```

### 2. SSH-Schlüssel vorbereiten

Stelle sicher, dass dein SSH-Schlüssel für den Tunnel vorhanden ist (z.B. `~/.ssh/tunnel_key`) und die richtigen Permissions hat:

```bash
chmod 600 ~/.ssh/tunnel_key
```

### 3. Container starten (Windows PowerShell)

```powershell
.\start-proxy.ps1 -TunnelHost 192.168.1.100 -SshKeyPath C:\Users\Admin\.ssh\tunnel_key -HopUser p01
```

### 3. Container starten (Linux/macOS)

```bash
chmod +x start-proxy.sh
./start-proxy.sh -h 192.168.1.100 -k ~/.ssh/tunnel_key -u p01
```

---

## Konfiguration

### Wichtige Variablen (in `.env`)

| Variable      | Beispiel                    | Beschreibung                                   |
|---------------|-----------------------------|------------------------------------------------|
| `TUNNEL_HOST` | `tunnel.example.com`        | IP oder Hostname des `ssh-auto-tunnel`-Servers |
| `TUNNEL_PORT` | `2201`                      | SSH-Port des Tunnel-Servers (default)          |
| `TUNNEL_USER` | `tunnel`                    | SSH-Benutzer für Tunnel (standard)             |
| `HOP_USER`    | `p01`, `p02`, `p03`, ...    | Welcher Teilnehmer ist Exit-Punkt?            |
| `SSH_KEY_PATH`| `/home/user/.ssh/tunnel_key` | Path zum SSH Private Key                       |

### Beispiel `.env` für verschiedene Hops

**Exit über Teilnehmer p01:**
```
TUNNEL_HOST=192.168.1.100
TUNNEL_PORT=2201
TUNNEL_USER=tunnel
HOP_USER=p01
SSH_KEY_PATH=/home/user/.ssh/tunnel_key
```

**Exit über Teilnehmer p02:**
```
HOP_USER=p02
```

---

## Proxy im Browser konfigurieren

### Firefox

1. **Einstellungen** → **Netzwerk-Einstellungen**
2. Scrollen zu **Proxy-Einstellungen** → **Manuelle Proxy-Konfiguration**
3. **SOCKS Host:** `<container-host-or-ip>` (z.B. `192.168.1.50`)
4. **Port:** `1080`
5. **Typ:** SOCKS v5
6. ✅ Haken bei **"DNS über SOCKS v5 senden"**

### Chrome / Edge

Option 1: **Systemproxy nutzen** (wenn Docker-Host Systemproxy setzt)

Option 2: **Browser-Erweiterung** (empfohlen)
- Installiere [FoxyProxy](https://chromewebstore.google.com/detail/foxyproxy/gcknhkkoolaabfmlnjonogaaifmnlmbp) oder [SwitchyOmega](https://chromewebstore.google.com/detail/proxy-switchyomega/padekgcemlokbadohgkichadfdjhcjai)
- New Proxy:
  - **Protocol:** SOCKS5
  - **Address:** `<container-host>`
  - **Port:** 1080

### Andere Browser/Apps

Nutze die gleiche Konfiguration:
- **SOCKS5 Proxy:** `<container-host>:1080`

---

## Docker Container verwalten

### Starten (mit Scripts)

**Windows:**
```powershell
.\start-proxy.ps1 -TunnelHost <ip> -SshKeyPath <path> -Action up
```

**Linux/macOS:**
```bash
./start-proxy.sh -h <ip> -k <path> -a up
```

### Manuell mit Docker Compose

```bash
# Start (erstelle .env zuerst!)
docker-compose up -d

# Logs
docker-compose logs -f

# Status
docker-compose ps

# Stop
docker-compose down

# Restart
docker-compose restart
```

---

## Problembehebung

### Container startet nicht

```bash
docker-compose logs
```

**Häufige Fehler:**

| Error | Lösung |
|-------|--------|
| `permission denied` für SSH-Key | `chmod 600 /path/to/key` |
| `Connection refused` | Prüfe TUNNEL_HOST und TUNNEL_PORT |
| `authentication failed` | Prüfe SSH-Key und TUNNEL_USER |
| `bind: address already in use` | `docker-compose down`, oder Port ändern |

### Proxy nicht erreichbar aus anderem PC

```bash
# Test von anderem PC im Netzwerk
nc -zv <container-host> 1080
```

Falls nicht erreichbar:
- Firewall auf Docker-Host prüfen: `sudo ufw allow 1080`
- Docker Port-Zuordnung prüfen: `docker-compose ps`
- Stelle sicher, dass `0.0.0.0:1080` in docker-compose.yml gesetzt ist

### Slow connection / Disconnects

Erhöhe SSH Keepalive in `docker-compose.yml`:

```yaml
environment:
  TUNNEL_HOST: "${TUNNEL_HOST}"
  # ... weitere Vars ...
  SSH_OPTS: "-o ServerAliveInterval=10 -o ServerAliveCountMax=5"
```

---

## Production Use

Für stabilen Dauerbetreieb:

1. **SSH-Key-Permissions:** `600` (nicht `644`)
2. **Container-Restart:** `restart: unless-stopped` (bereits in docker-compose.yml)
3. **Logging:** Logs rotieren automatisch (10MB max, 3 Dateien)
4. **Health Check:** Container überprüft Port laufend
5. **Auto-Reconnect:** `autossh` reconnected bei Disconnect
6. **Resource Limits** (optional für docker-compose.yml):
   ```yaml
   resources:
     limits:
       cpus: '0.5'
       memory: 128M
   ```

---

## Architektur

```
┌─────────────────────────────────────────────────────────────┐
│ Your Network                                                │
├─────────────────────────────────────────────────────────────┤
│ Browser/App → SOCKS5 Proxy Container (Port 1080)           │
│              ↓                                              │
│         SSH Tunnel (autossh)                               │
│              ↓                                              │
│    ssh-auto-tunnel Server (Port 2201)                      │
│              ↓                                              │
│    Exit Hop (p01, p02, p03, ...)                           │
│              ↓                                              │
│    Web / Remote Service                                     │
└─────────────────────────────────────────────────────────────┘
```

---

## Weitere Beispiele

### Proxy-Kette (mehrere Hops)

Wenn du über mehrere Hops gehen willst:

1. Container startet tunnel → p01
2. Nutzer in p01 startet zweiten Container → p02
3. Resultat: Traffic → p01 → p02 → Ziel

### Verschiedene Exit-Punkte parallel

Baue mehrere Services in docker-compose:

```yaml
services:
  socks-proxy-p01:
    build: .
    ports:
      - "1080:1080"
    environment:
      HOP_USER: p01
      # ...

  socks-proxy-p02:
    build: .
    ports:
      - "1081:1080"  # Verschiedener Port!
    environment:
      HOP_USER: p02
      # ...
```

---

## Sicherheit

⚠️ **Wichtig:**

- SSH-Keys sollten **nicht in Repos eingecheckt** werden
- SOCKS-Proxy sollte **nur aus vertrautem Netzwerk** erreichbar sein
- Nutze Firewall-Regeln, um Port 1080 auf LAN zu beschränken
- Berücksichtige, dass **alle Traffic durch einen Hop geht** (Single Point of Failure)

---

## Support & Lizenz

Repository: [https://github.com/ferdilutzenberger-spec/proxy-over-ssh](https://github.com/ferdilutzenberger-spec/proxy-over-ssh)

Lizenz: MIT (siehe `LICENSE`)
