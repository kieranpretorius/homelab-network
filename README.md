# Home lab 1: my lab gets internet, never my house network

**3 lab zones on 1 RHEL router. Every zone reaches the internet. No zone reaches the house network or my work computer.**

**Status (3 Dec 2026): Lab 1 done (v1).** 5 of 6 tests pass. Test 3 (zone to zone) is blocked in the firewall but not yet tested with a second device.

![Ping to the house network is rejected](docs/img/2026-12-03/t4-house-lan-blocked.png)

> **Kurz auf Deutsch:** Drei getrennte Netzwerkzonen (VLANs) mit einem RHEL-Router. Jede Zone hat Internet, aber keinen Zugriff auf das Hausnetz oder meinen Arbeitsrechner. 5 von 6 Tests bestanden.

## How it works

1. One old PC runs Red Hat Enterprise Linux (RHEL). It is the router for all lab zones, with only one network port ("router on a stick").
2. A UniFi switch keeps the zones apart. It marks (tags) each zone's traffic with a number, and sends all zones to RHEL over one cable (the trunk).
3. The RHEL firewall decides what each zone may reach: the internet yes, the house network no, other zones no.

## Diagram

```mermaid
flowchart TB
    NET((Internet)) --- HOUSE[House router<br/>192.168.1.0/24]
    HOUSE --- FRITZ[FRITZ!Box 7430<br/>in the flat]
    FRITZ -- LAN 1 --- WORK[Work thin client<br/>never part of the lab]
    FRITZ -- LAN 2 --- SW1
    subgraph SWITCH[UniFi Switch Lite 8 PoE]
        SW1[Port 1: uplink]
        SW2[Port 2: trunk<br/>VLAN 10, 20, 30 tagged]
        SW5[Port 5: TEST, VLAN 30]
        SW6[Port 6: LAB, VLAN 20]
    end
    SW2 --- RHEL[RHEL router rhel-lab<br/>firewall + DHCP + DNS]
    SW5 --- T[Test device<br/>10.10.30.x]
    SW6 --- L[Lab device<br/>10.10.20.x]
```

| Zone | VLAN | Addresses | Switch port | May reach |
|---|---|---|---|---|
| MGMT (management) | 10 | 10.10.10.0/24 | trunk only | Internet |
| LAB | 20 | 10.10.20.0/24 | 6 | Internet |
| TEST | 30 | 10.10.30.0/24 | 5 | Internet |
| House network | none | 192.168.1.0/24 | 1 (uplink) | Everything (not part of the lab) |

## Test results (3 Dec 2026)

Laptop Wi-Fi off for every test. Details: [log 07](docs/07-isolation-tests-log-2026-12-03.md).

| # | Test | Expected | Result |
|---|---|---|---|
| 0 | Laptop on port 5 gets a TEST address | 10.10.30.x | PASS: 10.10.30.179 |
| 1 | TEST → internet (`ping 1.1.1.1`) | Replies | PASS: 4/4 |
| 2 | TEST → DNS (`nslookup example.com`) | Resolves | PASS |
| 3 | TEST → a LAB device | Blocked | NOT TESTED: no second device |
| 4 | TEST → house network (`ping 192.168.1.1`) | Blocked | PASS: rejected by RHEL |
| 5 | Laptop on port 6 gets a LAB address + internet | 10.10.20.x + replies | PASS: 10.10.20.179, 4/4 |
| 6 | Work thin client | No change | PASS |

## Rebuild it in 3 steps

1. **RHEL:** install RHEL 9 on one disk, then run [`scripts/vlan-interfaces.sh`](scripts/vlan-interfaces.sh) (3 VLAN interfaces) and copy [`configs/dnsmasq/lab-vlans.conf`](configs/dnsmasq/lab-vlans.conf) to `/etc/dnsmasq.d/` (DHCP + DNS per zone). Then `sudo systemctl enable --now dnsmasq`.
2. **Firewall:** run [`scripts/firewall-zones.sh`](scripts/firewall-zones.sh) (one zone per VLAN, internet yes, house network no).
3. **Switch:** run the controller with [`scripts/unifi-controller.sh`](scripts/unifi-controller.sh) (or the Quadlet file in [`configs/podman/`](configs/podman/)), adopt the switch, create VLANs 10/20/30, set port 2 as trunk and ports 5/6 as access ports. Then plug RHEL into port 2. Steps with screenshots: [log 05](docs/05-switch-vlans-log-2026-12-02.md).

## Hardware

**Router PC (`rhel-lab`)**, checked with `hostnamectl`, `lscpu`, `free`, `lsblk`, `lspci`, `dmidecode`:

| Part | What it is | What it means for the lab |
|---|---|---|
| Mainboard | MSI H77MA-G43 (MS-7756), BIOS V1.10 | Old (2012), but stable |
| CPU | Intel Core i7-3770, 4 cores / 8 threads, up to 3.9 GHz, VT-x | Enough for routing, containers and small VMs |
| RAM | 24 GB DDR3-1333 (3 x 8 GB, 1 slot free) | Plenty for the next labs |
| Disk | Hitachi 1 TB hard disk (spinning, not SSD) | Slow to start programs. Health check 3 Dec: **PASSED**, 0 bad sectors, 53,759 hours on (about 6 years of running). Healthy but very old: check it once a month (`sudo smartctl -H /dev/sda`) and keep all configs in this repo |
| Network | 1 port, Realtek RTL8111 (1 Gbps) | Only 1 port, so all zones share it as a trunk ("router on a stick") |
| OS | RHEL 9.9, kernel 5.14 | Updated from 9.8 |

**Network:** Ubiquiti UniFi Switch Lite 8 PoE, FRITZ!Box 7430 (home router in the flat).

## Logs (newest last)

| Log | Day | What happened |
|---|---|---|
| [01](docs/01-topology.md) | — | First idea of the network |
| [02](docs/02-rebuild-log-2026-11-29.md) | Day 1 (29 Nov) | The RHEL box would not boot, so I rebuilt it |
| [03](docs/03-unifi-controller-log-2026-11-30.md) | Day 2 (30 Nov) | My UniFi switch wouldn't adopt (fix inside) |
| [04](docs/04-firewall-log-2026-12-02.md) | Day 3 (2 Dec), part 1 | Firewall zones + reboot test |
| [05](docs/05-switch-vlans-log-2026-12-02.md) | Day 3, part 2 | House network blocked, zones set up on the switch |
| [06](docs/06-trunk-cutover-log-2026-12-02.md) | Day 3, part 3 | Router moved to the switch, first device in TEST |
| [07](docs/07-isolation-tests-log-2026-12-03.md) | Day 4 (3 Dec) | My lab can't reach my house network: 5 of 6 tests pass |

Titles match the YouTube Shorts and LinkedIn posts: **Home lab 1 · Day N: result**.

All problems in one table: [problem log](docs/problem-log.md).

## Next

- Test 3 with a second device on port 6.
- Lab 2: monitoring (one ping check first).

## Safety

No passwords, hardware (MAC) addresses, public IPs or work data are published here.

**3 Dec 2026, privacy fix:** three switch screenshots from 2 Dec (02, 04, 05) showed MAC addresses. I blacked them out and rewrote the repo history, so the old versions are gone too. Commit IDs from before 3 Dec changed. Lesson: check every screenshot for MAC addresses before I commit.
- 17 Dec 2026 · Lab 2 · Day 1: node_exporter running on rhel-lab (127.0.0.1:9100, systemd service)
