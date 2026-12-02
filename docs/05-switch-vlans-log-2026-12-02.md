# Lab log, Wed 2 Dec 2026: Phase 5c + Phase 6a/b, house LAN blocked, VLANs and ports on the switch

Goal: close security finding 1 from [04](04-firewall-log-2026-12-02.md), then create the 3 VLANs in the UniFi controller and set up the trunk and access ports. Result: done. Nothing is plugged into the VLAN ports yet, so no client test today.

## Result

| Done | Still open |
|---|---|
| Lab VLANs blocked from the house LAN (rule only), VLANs 10/20/30 in UniFi, trunk on port 2, access ports 5 (TEST) and 6 (LAB), uplink limited to Default, ports labelled | RHEL is still on FRITZ!Box LAN 3, not on port 2. No client test yet |

## 1. Phase 5c: block the house LAN from the lab VLANs (15:50)

Runs on **RHEL** (`rhel-lab`).

```bash
sudo firewall-cmd --permanent --policy=vlans-out \
  --add-rich-rule='rule family="ipv4" destination address="192.168.1.0/24" reject'
sudo firewall-cmd --reload
sudo firewall-cmd --info-policy=vlans-out
```

Check:

```
vlans-out (active)
  target: ACCEPT
  ingress-zones: vlan10 vlan20 vlan30
  egress-zones: public
  rich rules:
        rule family="ipv4" destination address="192.168.1.0/24" reject
```

Zones unchanged, dnsmasq `active`, controller `Up (healthy)`, SSH never dropped.

How it works: the rich rule is checked before the policy target. Traffic from a lab VLAN to any 192.168.1.x address (house LAN, FRITZ!Box, every device on it) is rejected. Internet traffic still passes, because internet IPs are outside 192.168.1.0/24. DHCP and DNS still work, because dnsmasq runs on the box itself and the policy only controls traffic that goes *through* the box.

Small mistake on the way: I ran one check in Windows PowerShell instead of the RHEL session, so `grep` was "not recognized". Now I look for `[aetorius@rhel-lab ~]$` before I paste.

## 2. Phase 6a: VLAN networks in UniFi (15:55)

Browser (laptop): Settings -> Networks -> **New Virtual Network**, 3 times:

| Name | VLAN ID | Router |
|---|---|---|
| MGMT | 10 | Third-party Gateway |
| LAB | 20 | Third-party Gateway |
| TEST | 30 | Third-party Gateway |

- The Router field is greyed out: with no UniFi gateway, every network is "Third-party Gateway", like Default.
- No DHCP in UniFi. The yellow warning ("IP addresses and DHCP must be configured on your third-party gateway") is expected: dnsmasq on RHEL does that.
- IGMP Snooping and DHCP Guarding left off for now.

## 3. Phase 6b: port profiles (16:11)

Devices -> USW-Lite-8-PoE -> **Port Manager**:

| Port | Name | Native VLAN | Tagged VLANs |
|---|---|---|---|
| 1 | UPLINK (to FRITZ!Box LAN 2) | Default (1) | Block All |
| 2 | RHEL TRUNK | Default (1) | Custom: MGMT 10, LAB 20, TEST 30 |
| 5 | TEST 30 | TEST (30) | Block All |
| 6 | LAB 20 | LAB (20) | Block All |

- Port 2 keeps Default as native, so `enp2s0` (192.168.1.27) still works untagged when RHEL moves to this port. The VLANs arrive tagged on `enp2s0.10/.20/.30`.
- Port 1 was done last, because the switch reaches the controller through it. Only the tagged setting changed. 1.5 h later the uplink was still connected.

![Port 2 trunk settings](img/2026-12-02/04-port2-trunk.png)

![Port table after the changes](img/2026-12-02/05-port-table.png)

## 4. Labels (16:27)

![Labels on top of the switch](img/2026-12-02/06-switch-labels-top.jpg)

![Labels above the ports](img/2026-12-02/07-switch-labels-ports.jpg)

## 5. Lessons

**Lesson 10: close a security finding before you add devices, not after.** The block rule took 5 minutes, and it went in before anything could reach the VLANs.

**Lesson 11: change the port that carries your own management connection last.** If it breaks, you lose the controller and must fix it on site.

## 6. Next (task 3/5)

1. Move the RHEL cable from FRITZ!Box LAN 3 to switch port 2. SSH must keep working on 192.168.1.27.
2. Plug a test device into port 5 (TEST 30).
3. Test from that device: gets a 10.10.30.x IP, internet works, `ping 192.168.1.1` fails.
4. If I have a second device: put it on port 6 (LAB 20). The two devices must not reach each other. (A ping to 10.10.20.1 is not a valid test: that is RHEL's own address, and the box answers pings on all its IPs.)
