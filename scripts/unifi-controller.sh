#!/usr/bin/env bash
# Start the UniFi Network controller on rhel-lab with rootless podman.
# Run on: RHEL (rhel-lab), as the normal user (not root).
# No passwords or keys in this file. The admin account is created in the web wizard.
set -euo pipefail

# 1. Folder for the controller data (survives container restarts)
mkdir -p ~/unifi

# 2. Start the controller
#    --network host : sits directly on the house LAN, so devices can find it
#    :Z             : SELinux label so the container may write to ~/unifi
podman run -d --name unifi \
  --network host \
  -e TZ=Africa/Windhoek \
  -v ~/unifi:/unifi:Z \
  docker.io/jacobalberty/unifi:latest

# 3. Open the UniFi ports (needs sudo)
#    8080/tcp  device inform (devices report to the controller)
#    8443/tcp  web UI
#    3478/udp  STUN
#    10001/udp device discovery
#    6789/tcp  speed test
sudo firewall-cmd --permanent --add-port={8080/tcp,8443/tcp,3478/udp,10001/udp,6789/tcp}
sudo firewall-cmd --reload

# 4. Check
podman ps --filter name=unifi
echo "Open https://<rhel-ip>:8443 from your laptop."
echo "BEFORE adopting a device: Settings search 'inform' -> Inform Host Override = <rhel-ip>"
