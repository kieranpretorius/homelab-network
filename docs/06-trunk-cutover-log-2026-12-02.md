# Lab log, Wed 2 Dec 2026 (evening): router moved to the switch, first device in TEST (Lab 1, task 3/5)

**In plain words:** I moved the router (the RHEL box) from the home router to the new switch. Nothing broke. Then I plugged my laptop into the TEST port, and the router gave it a TEST address automatically.

## Result

| Done | Still open |
|---|---|
| RHEL on switch port 2 (trunk), all services still up, laptop got its first TEST address (10.10.30.179) | Isolation tests (done next morning, see [07](07-isolation-tests-log-2026-12-03.md)) |

## 1. Move the RHEL cable (22:10)

Cable moved from FRITZ!Box LAN 3 to **switch port 2 (RHEL TRUNK)**. SSH from the laptop kept working.

Check on **RHEL** (`rhel-lab`):

```bash
ip -br addr | grep enp2s0
ping -c 3 192.168.1.1
systemctl is-active dnsmasq
podman ps --format '{{.Names}} {{.Status}}'
```

| Check | Result |
|---|---|
| Main port + 3 VLAN ports | All UP: 192.168.1.27, 10.10.10.1, 10.10.20.1, 10.10.30.1 |
| Ping to the house router | 3/3 replies |
| DHCP and DNS (dnsmasq) | `active` |
| UniFi controller | `Up (healthy)` |

![RHEL checks after the move](img/2026-12-02/08-rhel-on-trunk-port.png)

## 2. Laptop on the TEST port (22:15)

Laptop Ethernet into **switch port 5 (TEST, VLAN 30)**.

- dnsmasq gave the laptop **10.10.30.179** on `enp2s0.30` (DISCOVER, OFFER, REQUEST, ACK). It renewed the lease at 22:18.
- `ipconfig` on the laptop: 10.10.30.179, gateway 10.10.30.1.
- `tcpdump` on RHEL: every frame from port 5 arrives with a **VLAN 30 tag**. So the switch labels the traffic correctly.

![First lease in the dnsmasq log](img/2026-12-02/09-first-lease-vlan30.png)

![Laptop ipconfig on VLAN 30](img/2026-12-02/10-laptop-ipconfig-vlan30.png)

Hardware addresses (MAC) are blacked out in the screenshots. The tcpdump screenshot is not published, because every line shows MAC addresses.

## 3. Problems seen

| Symptom | Likely cause | Status |
|---|---|---|
| SSH to RHEL dropped 3 times, right after the lease and the renewal | The laptop was on Wi-Fi and VLAN 30 at the same time. For a short time, Windows sent SSH over VLAN 30, and the firewall blocks SSH from VLAN 30. | Not a fault: the firewall did its job. Fix for tests: Wi-Fi off |
| First frames show a 169.254.x address | Windows uses a temporary address until DHCP answers | Normal |

## 4. Lessons

**Lesson 12: one network at a time when you test.** With Wi-Fi and Ethernet both on, you cannot tell which path the traffic took.

## Next (task 4/5)

Isolation tests with Wi-Fi off. Done on 3 Dec, see [07](07-isolation-tests-log-2026-12-03.md).
