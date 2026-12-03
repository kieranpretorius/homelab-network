#!/usr/bin/env bash
# Phase 5b + 5c: routing and firewall for the lab VLANs.
# Run on: RHEL (rhel-lab), after scripts/vlan-interfaces.sh.
# Result: each VLAN in its own zone, VLANs reach the internet, not the house LAN, not each other.
# Keep a second SSH session open while it runs. SSH stays in zone public on enp2s0.
set -euo pipefail

# 1. Let the box route between its interfaces
echo 'net.ipv4.ip_forward = 1' | sudo tee /etc/sysctl.d/90-forward.conf
sudo sysctl --system

# 2. One zone per VLAN. Only DHCP and DNS may reach the box itself.
for v in 10 20 30; do
  sudo firewall-cmd --permanent --new-zone=vlan$v
  sudo firewall-cmd --permanent --zone=vlan$v --add-service=dhcp --add-service=dns
done

# 3. VLANs out to the internet through zone public, with NAT
sudo firewall-cmd --permanent --zone=public --add-masquerade
sudo firewall-cmd --permanent --new-policy=vlans-out
for v in 10 20 30; do
  sudo firewall-cmd --permanent --policy=vlans-out --add-ingress-zone=vlan$v
done
sudo firewall-cmd --permanent --policy=vlans-out --add-egress-zone=public
sudo firewall-cmd --permanent --policy=vlans-out --set-target=ACCEPT

# 4. But never to the house LAN
sudo firewall-cmd --permanent --policy=vlans-out \
  --add-rich-rule='rule family="ipv4" destination address="192.168.1.0/24" reject'
sudo firewall-cmd --reload

# 5. Put each VLAN interface in its zone (stored in the NetworkManager connection)
for v in 10 20 30; do
  c=$(nmcli -g GENERAL.CONNECTION dev show enp2s0.$v)
  sudo nmcli con mod "$c" connection.zone vlan$v
  sudo nmcli con up "$c"
done

# 6. Check
sudo firewall-cmd --get-active-zones
sudo firewall-cmd --info-policy=vlans-out
# No policy between vlan10/20/30, so VLAN-to-VLAN traffic is dropped by default.
