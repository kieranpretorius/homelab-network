#!/usr/bin/env bash
# Phase 5a: tagged VLAN sub-interfaces on the single NIC (router-on-a-stick).
# Run on: RHEL (rhel-lab). enp2s0 stays untagged = house LAN / WAN.
set -euo pipefail
for v in 10 20 30; do
  sudo nmcli con add type vlan con-name vlan$v ifname enp2s0.$v dev enp2s0 id $v \
    ipv4.method manual ipv4.addresses 10.10.$v.1/24 ipv6.method disabled
done
ip -br addr
# Revert: sudo nmcli con delete vlan10 vlan20 vlan30
