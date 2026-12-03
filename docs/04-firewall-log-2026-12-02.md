# Home lab 1 · Day 3 (2 Dec), part 1: firewall zones + reboot test

Goal for today (Phase 5b): prove the setup survives a reboot, turn on IP forwarding, put each lab VLAN in its own firewalld zone, and give the switch a fixed IP. Result: done. One bug found in the reboot test and fixed.

## Result

| Done | Found and fixed | Still open |
|---|---|---|
| Reboot-safe VLANs, IP forwarding, 1 firewalld zone per VLAN, NAT, switch on static IP | dnsmasq failed at boot (start order) -> `bind-dynamic` | Lab VLANs could reach the house LAN -> blocked in Phase 5c, see [05](05-switch-vlans-log-2026-12-02.md) |

All commands run on **RHEL** (`rhel-lab`) unless marked otherwise.

## 1. Backup first (11:40)

- RHEL: copied `/etc/NetworkManager/system-connections`, `/etc/firewalld` and `/etc/dnsmasq.d` to `~/backup-2dec`.
- Browser (laptop): UniFi -> Settings -> System -> Backups -> Download. Two backups: 11:42 (before) and 14:43 (after).
- Laptop PowerShell: `scp -r aetorius@192.168.1.27:~/backup-2dec ...` to keep a copy off the box. 9 files copied.
- The `.unf` backups stay on my laptop, not in this repo. They hold the controller login hash and the switch adoption keys.

## 2. Reboot test (11:43): one fail

`sudo systemctl reboot`, then checked:

| Check | Command | Result |
|---|---|---|
| VLAN interfaces | `ip -br addr \| grep enp2s0` | OK: `.10`, `.20`, `.30` up with 10.10.x.1/24 |
| UniFi controller (Quadlet) | `podman ps` | OK: `Up (healthy)` |
| DHCP/DNS | `systemctl is-active dnsmasq` | **failed** |

### Problem 5: dnsmasq fails at boot, works when started by hand

- **Symptom:** after the reboot, dnsmasq was `failed` (`FAILED to start up`, `status=2/INVALIDARGUMENT`). `systemctl is-enabled` said `enabled`. A manual `sudo systemctl restart dnsmasq` worked and gave out all 3 DHCP ranges.
- **Cause:** start order. With `bind-interfaces`, dnsmasq binds to each listed interface once, at start. At boot it started before NetworkManager had brought up `enp2s0.10/.20/.30`, so the interfaces did not exist yet and dnsmasq quit. By hand, the interfaces were already there.
- **Fix:** `bind-dynamic` instead of `bind-interfaces` (in `/etc/dnsmasq.conf` and in [`../configs/dnsmasq/lab-vlans.conf`](../configs/dnsmasq/lab-vlans.conf)). dnsmasq then starts anyway and binds to an interface as soon as it comes up.
  ```bash
  sudo sed -i 's/^bind-interfaces$/bind-dynamic/' /etc/dnsmasq.conf /etc/dnsmasq.d/*.conf
  sudo dnsmasq --test
  ```
- **In plain words:** with `bind-interfaces`, dnsmasq looks for its 3 VLAN doors once, when it starts. At boot the doors were not built yet, so it gave up. With `bind-dynamic` it keeps watching, and opens each door as soon as it appears.
- **Check:** second reboot (13:24): all 4 interfaces up, dnsmasq `active`, controller `Up`.

## 3. IP forwarding (13:25)

```bash
echo 'net.ipv4.ip_forward = 1' | sudo tee /etc/sysctl.d/90-forward.conf
sudo sysctl --system
sysctl net.ipv4.ip_forward   # = 1
```

Found while checking: all 3 VLAN interfaces were still in zone `public`, together with `enp2s0`, and `public` had `forward: yes`. So the VLANs could talk to each other and reach SSH, Cockpit and the UniFi ports on the box. Section 4 closes that.

## 4. firewalld zones + policy (13:26)

Plan: one zone per VLAN, only DHCP and DNS allowed into the box from a VLAN. One policy lets the VLANs out through `public` with NAT. There is no policy between the VLAN zones, so VLAN-to-VLAN is dropped by default.

Note: my plan said "runtime first, then `--runtime-to-permanent`". That does not work here: `--new-zone` and `--new-policy` only exist with `--permanent`. It was still safe, because SSH comes in on `enp2s0`, which stayed in `public` with `ssh` allowed. I kept a second SSH session open during `--reload`.

```bash
for v in 10 20 30; do
  sudo firewall-cmd --permanent --new-zone=vlan$v
  sudo firewall-cmd --permanent --zone=vlan$v --add-service=dhcp --add-service=dns
done
sudo firewall-cmd --permanent --zone=public --add-masquerade
sudo firewall-cmd --permanent --new-policy=vlans-out
for v in 10 20 30; do
  sudo firewall-cmd --permanent --policy=vlans-out --add-ingress-zone=vlan$v
done
sudo firewall-cmd --permanent --policy=vlans-out --add-egress-zone=public
sudo firewall-cmd --permanent --policy=vlans-out --set-target=ACCEPT
sudo firewall-cmd --reload

# bind each VLAN interface to its zone (stored in the NetworkManager connection)
for v in 10 20 30; do
  c=$(nmcli -g GENERAL.CONNECTION dev show enp2s0.$v)
  sudo nmcli con mod "$c" connection.zone vlan$v
  sudo nmcli con up "$c"
done
```

Check (`firewall-cmd --get-active-zones`, `--info-policy=vlans-out`):

```
public   interfaces: enp2s0
vlan10   interfaces: enp2s0.10
vlan20   interfaces: enp2s0.20
vlan30   interfaces: enp2s0.30
vlans-out (active)  target: ACCEPT
  ingress-zones: vlan10 vlan20 vlan30   egress-zones: public
public masquerade: yes
```

SSH never dropped.

![firewalld zones and NetworkManager connections](img/2026-12-02/01-zones-and-connections.png)

## 5. Switch on a fixed IP (14:15)

- `ip route | grep default` -> gateway `192.168.1.1`.
- UniFi: Devices -> USW-Lite-8-PoE -> Settings -> IP Settings -> **Static**: 192.168.1.166 / 255.255.255.0, gateway and DNS 192.168.1.1.
- Switch stayed **Online**, **Up to date**.

![Switch online at 192.168.1.166](img/2026-12-02/02-switch-online.png)

![Switch IP settings: static](img/2026-12-02/03-switch-static-ip.png)

- Risk: the house router can still hand 192.168.1.166 to another device. Reserve it there when I have access.

## 6. Lessons

**Lesson 7: a reboot test finds what a manual test hides.** dnsmasq worked every time I started it by hand. Only the reboot showed the start-order bug.

**Lesson 8: with interfaces that come up late (VLANs, Wi-Fi, VPN), use `bind-dynamic` in dnsmasq, not `bind-interfaces`.**

**Lesson 9: check which zone an interface is in before you write rules.** New interfaces land in the default zone (`public`) and get everything that zone allows.

## 7. Open points

### Security finding 1 (rule added 2 Dec, client test still open: see [05](05-switch-vlans-log-2026-12-02.md))

- **Finding:** the lab VLANs may reach the house LAN (192.168.1.0/24), not only the internet. My goal from 30 Nov ("internet yes, house network never") is not met yet.
- **Cause:** `vlans-out` allows all traffic to zone `public`, and the house LAN sits behind `public`.
- **Impact today:** none. No device is on a lab VLAN yet.
- **Fix (Phase 5c):** reject 192.168.1.0/24 in `vlans-out`, keep internet, then test from a VLAN client.
- **Rule:** fix before Phase 6 puts devices on the VLANs.

### Other open points

1. **Nothing is tested from a client yet.** `rhel-lab` is still on FRITZ!Box LAN 3, not on switch port 2, so no device can reach a VLAN. Phase 6: trunk to RHEL on port 2, access ports per VLAN, then test DHCP, internet and isolation from a real client.

## 8. Next

- Phase 5c: block 192.168.1.0/24 from the lab VLANs.
- Phase 6: switch VLANs + trunk in the controller, move `rhel-lab` to switch port 2, client tests.
