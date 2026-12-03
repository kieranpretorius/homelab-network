# Home lab 1 · Day 2 (30 Nov): my UniFi switch wouldn't adopt (fix inside)

Goal for today (Phase 3b): run the UniFi Network controller on `rhel-lab` in a container and adopt the UniFi Switch Lite 8 PoE. Result: done. The switch is **Online** and **Up to date**. Here is every step, and every problem I hit on the way.

## 1. Topology today

```
House ISP gateway (192.168.1.0/24)
   |  long cable
FRITZ!Box 7430 (only passes the house network through)
   |-- LAN 1 -> work PC (not touched, stays isolated from the lab)
   |-- LAN 2 -> UniFi Switch Lite 8 PoE, port 1 (new today, 192.168.1.166)
   |-- LAN 3 -> RHEL box rhel-lab (enp2s0, 192.168.1.27/24)
   `-- LAN 4 -> long cable from the house

rhel-lab runs the UniFi Network controller (podman, version 10.0.162)
```

Why a controller: the UniFi switch has no web page of its own for VLANs. A controller must adopt it first. I run the controller on my own RHEL box, so I don't need a UniFi gateway or a cloud account.

## 2. What I did

All commands below run on **RHEL** (`rhel-lab`) unless marked otherwise.

1. Pulled the image: `podman pull docker.io/jacobalberty/unifi:latest` (808 MB).
2. Started the controller. The full command is in [`../scripts/unifi-controller.sh`](../scripts/unifi-controller.sh).
   - `--network host`: the controller sits directly on the house network, so the switch can find it.
   - `-v ~/unifi:/unifi:Z`: settings survive a restart. `:Z` sets the SELinux label so the container may write there.
   - Rootless podman: the container runs as my normal user, not as root on the host.
3. Opened the UniFi ports in firewalld (8080/tcp, 8443/tcp, 3478/udp, 10001/udp, 6789/tcp).
4. `podman ps` showed `Up (healthy)`.
5. **Browser** (my laptop): `https://192.168.1.27:8443` -> setup wizard.
   - Server name `rhel-lab`, country South Africa (only Wi-Fi rules depend on it; I have no access points).
   - The login screen asks for a UI cloud account. I clicked **Advanced Setup** (bottom left) -> **Skip** -> created a **local admin account only**. No cloud, no remote access.
6. Powered the switch and connected FRITZ!Box LAN 2 -> switch port 1.
7. Adopted the switch (after the problems in section 3).

## 3. Problem log

### Problem 1: "Not secure" in the browser

- **Symptom:** the browser shows "Not secure" on `https://192.168.1.27:8443`.
- **Cause:** the controller uses a self-signed certificate. The traffic is encrypted, but no trusted authority signed the certificate, so the browser cannot check who it talks to.
- **Fix:** none needed for a lab on my own network. Later idea: my own small certificate authority (`mkcert`) or a reverse proxy (Caddy) with an internal certificate.

### Problem 2: warnings in `podman logs`

- **Symptom:** `WARNING: Running UniFi in insecure (root) mode` and `system.properties (No such file or directory)`.
- **Cause:** root *inside* the container. With rootless podman, that root maps to my normal user on the host, so it has no real root power. `system.properties` does not exist on a first start.
- **Fix:** none needed. Both are normal on the first start.

### Problem 3: switch stuck at "Connection Interrupted"

- **Symptom:** the switch showed up, went to **Adopting**, then **Connection Interrupted** ("Click to Resolve"). It had an IP (192.168.1.166), so the network itself was fine.
- **Cause (most likely):** a UniFi device must report back to the controller on TCP 8080 (the "inform" address). A controller inside a container can tell the device the wrong address to report to. The adoption started with that wrong address, so it never finished.
- **What I tried:**
  1. Set **Inform Host Override** = `192.168.1.27`. In Network 10.x it is not under System. I found it with the settings search (type `inform`): **UniFi Devices -> Device Updates and Settings -> Device Settings -> Inform Host Override**.
  2. Waited 3 min: still interrupted. The half-finished adoption did not recover by itself.
  3. Tried SSH to the switch to run `set-inform` by hand. Both the new device login and the factory login were refused (see problem 4).
- **Fix:** removed the switch in the controller, factory reset it (paperclip in the reset hole for about 10 s, until the LED flashed), waited 2 min, clicked **Adopt** again. This time the inform override was already set. Result: **Online**, firmware updated, **Up to date**.

### Problem 4: SSH to the switch refused with every password

- **Symptom (laptop PowerShell):** `ssh <device-user>@192.168.1.166` and `ssh ubnt@192.168.1.166` both ended with `Permission denied`.
- **Cause:** the switch was half-adopted. The controller had started to replace the factory login, but the adoption stopped before the new login was active. So neither login worked.
- **Fix:** the factory reset from problem 3. After a reset the switch also gets a new SSH host key, so I first removed the old one on my laptop with `ssh-keygen -R 192.168.1.166`.

### Known limit: uplink is 100 Mbps

- The controller shows the switch uplink as **FE** (Fast Ethernet, 100 Mbps).
- Cause: the FRITZ!Box 7430 LAN ports only do 100 Mbps. Traffic inside the lab (switch <-> RHEL) will still run at 1 Gbps. Only traffic to the house network and the internet is capped. Fine for this lab.

## 4. Lessons

**Lesson 4: with a controller in a container, set the Inform Host Override BEFORE the first adoption.** I set it after the first try, and the half-finished adoption could not recover.

**Lesson 5: a half-adopted UniFi device locks you out of SSH. The fastest fix: remove it in the controller, factory reset, adopt again.**

**Lesson 6: use the settings search in new software.** The menus in UniFi Network 10.x differ from older guides. Searching `inform` found the setting in seconds.

## 5. Videos

- YouTube Short 1: https://youtube.com/shorts/e_F6giZMbTo
- YouTube Short 2: https://youtube.com/shorts/Iud_zQwCxa4

## 6. Next steps

1. Give the switch a fixed IP (192.168.1.166) in the controller.
2. Phase 5a: VLAN sub-interfaces on `enp2s0` (RHEL as router-on-a-stick), DHCP with dnsmasq. Keep `enp2s0` untagged as WAN so SSH does not break.
3. Phase 5b: IP forwarding, firewalld zones, NAT. Lab VLANs may reach the internet but never the house network.
4. Phase 6: VLANs, trunk port (to RHEL) and access ports on the switch, in the controller.
5. Later: start the controller as a systemd service (Quadlet) so it survives a reboot.

## 7. Phase 5a done (10:47): VLAN sub-interfaces + DHCP

- Created `enp2s0.10`, `.20`, `.30` with `nmcli` (script: [`../scripts/vlan-interfaces.sh`](../scripts/vlan-interfaces.sh)). Gateways: 10.10.10.1 (MGMT), 10.10.20.1 (LAB), 10.10.30.1 (TEST). `enp2s0` keeps 192.168.1.27, so SSH never dropped.
- dnsmasq gives DHCP only on the VLAN interfaces (config: [`../configs/dnsmasq/lab-vlans.conf`](../configs/dnsmasq/lab-vlans.conf)). `bind-interfaces` + `no-dhcp-interface=enp2s0` keep it off the house LAN.
- Check: `ss -ulnp` shows DNS only on 127.0.0.1 and the 3 gateways. DHCP listens on 0.0.0.0:67 because DHCP requests are broadcasts; dnsmasq still answers only on the VLAN interfaces.
- Small problem: the first `ip -br addr` showed no IP on `enp2s0.30`. It was only timing (checked right after creating it). The second check showed 10.10.30.1/24.
- Revert plan: `sudo nmcli con delete vlan10 vlan20 vlan30`.

## 8. Controller survives a reboot (10:50): Quadlet

- `loginctl enable-linger aetorius`: my user services run without a login.
- The manual `podman run` container is replaced by a Quadlet file: [`../configs/podman/unifi.container`](../configs/podman/unifi.container) in `~/.config/containers/systemd/`. systemd generates `unifi.service` from it, with `Restart=always`.
- Data stayed in `~/unifi`, so the settings and the adopted switch were kept.
- Small problem: a paste cut the first letter (`kdir` instead of `mkdir`), so the file could not be written. Ran it again.
- Check: `systemctl --user is-active unifi` = `active`, `podman ps` = `Up (healthy)`.
- Still to do: a real reboot test.

## 9. Next

- Phase 5b: IP forwarding, firewalld zones, NAT. No client can get a lease yet: the firewall rules and the switch trunk (Phase 6) are still missing.

## 10. Clip of today's fix

- YouTube Short 3: "Day 2 home lab: my UniFi switch wouldn't adopt (fix inside)": https://youtube.com/shorts/wW0zqlrqx5Q
