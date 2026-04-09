FROM alpine:latest

# Install SSH client and autossh for reliable tunneling
RUN apk add --no-cache openssh-client autossh bash

# Create unprivileged user
RUN addgroup -g 1000 proxy && adduser -D -u 1000 -G proxy proxy

# Create SSH config directory
RUN mkdir -p /home/proxy/.ssh && chown proxy:proxy /home/proxy/.ssh

# Copy SSH key (will be mounted or passed at runtime)
# For security, keys should be mounted as volumes or passed via secrets

# Expose SOCKS proxy port
EXPOSE 1080

# Switch to unprivileged user
USER proxy

# Default command: start SSH SOCKS tunnel
# Variables can be overridden: TUNNEL_HOST, TUNNEL_PORT, TUNNEL_USER, HOP_USER
CMD ["/bin/bash", "-c", "\
  autossh \
    -M 0 \
    -N \
    -D 0.0.0.0:1080 \
    -o StrictHostKeyChecking=no \
    -o ServerAliveInterval=30 \
    -o ServerAliveCountMax=3 \
    -J tunnel@${TUNNEL_HOST:-localhost} \
    -p ${TUNNEL_PORT:-2201} \
    ${HOP_USER:-user}@localhost \
    2>&1 \
"]
