# Docker SOCKS Proxy Launcher für Windows PowerShell

param(
    [string]$TunnelHost,
    [string]$HopUser = "p01",
    [string]$TunnelPort = "2201",
    [string]$SshKeyPath,
    [string]$Action = "up"
)

# Farben für Output
$ForegroundColor_Success = "Green"
$ForegroundColor_Info = "Cyan"
$ForegroundColor_Warning = "Yellow"
$ForegroundColor_Error = "Red"

function Show-Usage {
    Write-Host @"
Usage: .\start-proxy.ps1 -TunnelHost <host> -HopUser <hop> [-TunnelPort <port>] [-SshKeyPath <path>] [-Action <action>]

Required Parameters:
  -TunnelHost      SSH tunnel server hostname or IP (e.g., 192.168.1.100)
  -SshKeyPath      Path to SSH private key (e.g., C:\Users\User\.ssh\id_rsa)

Optional Parameters:
  -HopUser         Exit participant (default: p01)
  -TunnelPort      SSH tunnel port (default: 2201)
  -Action          Action to perform: 'up', 'down', 'restart', 'status' (default: up)

Examples:
  .\start-proxy.ps1 -TunnelHost 192.168.1.100 -SshKeyPath C:\Users\User\.ssh\tunnel_key -HopUser p01
  .\start-proxy.ps1 -TunnelHost tunnel.example.com -SshKeyPath C:\Users\User\.ssh\id_rsa -Action restart
  .\start-proxy.ps1 -TunnelHost tunnel.example.com -SshKeyPath C:\Users\User\.ssh\id_rsa -Action down
"@
}

function Check-Docker {
    Write-Host "[*] Überprüfe Docker Installation..." -ForegroundColor $ForegroundColor_Info
    $dockerTest = docker --version 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[!] Docker ist nicht installiert oder nicht im PATH" -ForegroundColor $ForegroundColor_Error
        Write-Host "[!] Bitte Docker Desktop installieren: https://www.docker.com/products/docker-desktop" -ForegroundColor $ForegroundColor_Error
        exit 1
    }
    Write-Host "[+] Docker gefunden: $dockerTest" -ForegroundColor $ForegroundColor_Success
}

function Validate-Input {
    if ([string]::IsNullOrWhiteSpace($TunnelHost)) {
        Write-Host "[!] -TunnelHost erforderlich" -ForegroundColor $ForegroundColor_Error
        Show-Usage
        exit 1
    }
    
    if ([string]::IsNullOrWhiteSpace($SshKeyPath)) {
        Write-Host "[!] -SshKeyPath erforderlich" -ForegroundColor $ForegroundColor_Error
        Show-Usage
        exit 1
    }
    
    if (!(Test-Path $SshKeyPath)) {
        Write-Host "[!] SSH-Schlüssel nicht gefunden: $SshKeyPath" -ForegroundColor $ForegroundColor_Error
        exit 1
    }
    
    Write-Host "[+] Eingaben validiert" -ForegroundColor $ForegroundColor_Success
}

function Create-EnvFile {
    Write-Host "[*] Erstelle .env Datei..." -ForegroundColor $ForegroundColor_Info
    
    $envContent = @"
TUNNEL_HOST=$TunnelHost
TUNNEL_PORT=$TunnelPort
TUNNEL_USER=tunnel
HOP_USER=$HopUser
SSH_KEY_PATH=$SshKeyPath
"@
    
    Set-Content -Path ".env" -Value $envContent
    Write-Host "[+] .env erstellt" -ForegroundColor $ForegroundColor_Success
}

function Start-Proxy {
    Write-Host "[*] Starte SOCKS Proxy Container..." -ForegroundColor $ForegroundColor_Info
    docker-compose up -d
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[+] Container erfolgreich gestartet" -ForegroundColor $ForegroundColor_Success
        Write-Host ""
        Write-Host "=== PROXY KONFIGURATION ===" -ForegroundColor $ForegroundColor_Success
        Write-Host "  Proxy Host:  127.0.0.1" -ForegroundColor $ForegroundColor_Success
        Write-Host "  Proxy Port:  1080" -ForegroundColor $ForegroundColor_Success
        Write-Host "  Proxy Type:  SOCKS5" -ForegroundColor $ForegroundColor_Success
        Write-Host "  Exit Hop:    $HopUser" -ForegroundColor $ForegroundColor_Success
        Write-Host ""
        Write-Host "Browser-Konfiguration:" -ForegroundColor $ForegroundColor_Info
        Write-Host "  Firefox: Einstellungen > Netzwerk > Proxy: 127.0.0.1:1080 (SOCKS5, DNS auswählen)" -ForegroundColor $ForegroundColor_Info
        Write-Host "  Chrome:  Mit FoxyProxy/SwitchyOmega: 127.0.0.1:1080 (SOCKS5)" -ForegroundColor $ForegroundColor_Info
        Write-Host ""
        Write-Host "Logs anschauen:" -ForegroundColor $ForegroundColor_Info
        Write-Host "  docker-compose logs -f" -ForegroundColor $ForegroundColor_Info
    } else {
        Write-Host "[!] Fehler beim Starten des Containers" -ForegroundColor $ForegroundColor_Error
        exit 1
    }
}

function Stop-Proxy {
    Write-Host "[*] Stoppe SOCKS Proxy Container..." -ForegroundColor $ForegroundColor_Info
    docker-compose down
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[+] Container gestoppt" -ForegroundColor $ForegroundColor_Success
    }
}

function Restart-Proxy {
    Write-Host "[*] Starte Proxy neu..." -ForegroundColor $ForegroundColor_Info
    docker-compose restart
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[+] Container neu gestartet" -ForegroundColor $ForegroundColor_Success
    }
}

function Show-Status {
    Write-Host "[*] Container Status:" -ForegroundColor $ForegroundColor_Info
    docker-compose ps
}

# Main execution
if ($Action -eq "help") {
    Show-Usage
    exit 0
}

Check-Docker
Validate-Input
Create-EnvFile

switch ($Action.ToLower()) {
    "up" {
        Start-Proxy
    }
    "down" {
        Stop-Proxy
    }
    "restart" {
        Restart-Proxy
    }
    "status" {
        Show-Status
    }
    default {
        Write-Host "[!] Unbekannte Action: $Action" -ForegroundColor $ForegroundColor_Error
        Show-Usage
        exit 1
    }
}
