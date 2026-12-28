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
| Backup disk | SSD, added 22 Dec, mounted on `/backup` | Holds the backups of the whole server, because the main disk is old ([Backup](#backup)) |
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
| [08](docs/08-backup-log-2026-12-22.md) | Backup · Day 1 (22 Dec) | My hard drive died, so I got an SSD ([video](https://youtube.com/shorts/nvoZPeSNm1Q)) |
| [09](docs/09-backup-log-2026-12-27.md) | Backup · Day 2 (27 Dec) | The first full backup of my server works |

Titles match the YouTube Shorts and LinkedIn posts: **Home lab 1 · Day N: result**.

All problems in one table: [problem log](docs/problem-log.md).

## Next

- Test 3 with a second device on port 6.
- Lab 2: monitoring. Done on 18 Dec, see [below](#lab-2-monitoring).

## Lab 2: Monitoring

**Goal:** see the health of rhel-lab (CPU, RAM, disk, network) on one screen, and get an alert when something breaks or someone scans it.

**Status (18 Dec 2026): Lab 2 done.** All 4 alert tests pass.

- 17 Dec 2026 · Lab 2 · Day 1: node_exporter running on rhel-lab (127.0.0.1:9100, systemd service)

### Setup

| Part | What it does | How it runs |
|---|---|---|
| node_exporter | Reads CPU, RAM, disk and network numbers from Linux | systemd service on 127.0.0.1:9100, plus 2 extra ICMP counters from [`configs/node_exporter/netstat-fields.conf`](configs/node_exporter/netstat-fields.conf) (copy to `/etc/systemd/system/node_exporter.service.d/`) |
| Prometheus | Collects those numbers every 15 s, stores them, and checks the alert rules | rootless Podman container (Quadlet) on 127.0.0.1:9090 |
| Grafana | Draws the numbers as graphs | rootless Podman container (Quadlet) on 127.0.0.1:3000 |
| Grafana dashboard | "Node Exporter Full" (grafana.com ID 1860) | Loaded from files in [`configs/grafana/`](configs/grafana/), not clicked together by hand |
| Alert rules | NodeExporterDown, DiskAlmostFull, PossiblePortScan | [`configs/alerts.yml`](configs/alerts.yml) |

**Dashboard from files:** Grafana reads the dashboard and the data source from files when it starts (this is called "provisioning"). The Prometheus data source has a fixed ID (uid `prometheus`), and the dashboard picks it through its data source setting. So after a rebuild, copying [`configs/grafana/`](configs/grafana/) back should bring the dashboard back without any clicks. I have not tested a full rebuild yet.

**Why 127.0.0.1 only:** all three programs listen only on the box itself. Nothing is open to the house network or the lab zones, and I did not open any firewall port. To see the web pages, I open an SSH tunnel from my laptop:

```
ssh -L 3000:127.0.0.1:3000 -L 9090:127.0.0.1:9090 <user>@192.168.1.27
```

Then Grafana is at `http://localhost:3000` and Prometheus at `http://localhost:9090` on the laptop. The traffic goes through SSH, which is already allowed and encrypted.

### Tests (17 Dec 2026)

| Test | How | Result |
|---|---|---|
| node_exporter down | `sudo systemctl stop node_exporter`; alert went Pending, then Firing after about 75 s; after start it returned to inactive | PASS: NodeExporterDown fires and clears |
| Port scan, local | From rhel-lab itself: connect to 127.0.0.1 ports 1-5000 for 90 s (8,500 tries) | PASS: PossiblePortScan fires after 16 s at 94 rejects per second (normal: 0.09/s). Clears about 1 min after the scan stops (tested with the old rule) |
| Port scan from the network | From my laptop: scan 192.168.1.27 ports 1-1024 (17:50-17:54) | PASS: PossiblePortScan fires at 17:50:45 and stays firing until 17:54:40, the whole time the scan reaches rhel-lab. Peak 5.0 per second, threshold 2 (normal: about 0.1/s) |
| DiskAlmostFull (18 Dec) | Unit test with fake data in [`configs/alerts-test.yml`](configs/alerts-test.yml), run with `promtool test rules`. Disk 85% full: no alert at 3 min, alert at 6 min. Disk 50% full: no alert | PASS. I also changed the test to expect the alert at 4 min, and it failed as it should |

The local test proves the alert logic works. The network test proves the alert also sees a real scan from another device.

### Problems and fixes

| Problem | Cause | Fix |
|---|---|---|
| `git push` was rejected | My clone on rhel-lab was old: it had the repo history from before the 3 Dec privacy fix (history rewritten) | Reset the clone to `origin/main`. No force-push |
| `curl 127.0.0.1:9100/metrics` failed the first time | I ran curl before the service had started | Start the service, check `systemctl status`, then curl |
| Grafana page did not load at first | Grafana needs about 30 s on its first start | Wait about 30 s, then reload |
| The first scan from my laptop did not fire the port-scan alert | The kernel sends at most about 1 "port blocked" (ICMP) reply per second to one host. The old rule counted only the replies sent, so a real scan stayed far under 5 per second (it peaked at 0.49/s in my first network scan) | Also count the replies the kernel held back: `Icmp_OutDestUnreachs` + `Icmp_OutRateLimitHost` + `Tcp_OutRsts`. With threshold 5 the second scan fired only briefly at 5.1/s, so the threshold is now 2 |
| My edit to `alerts.yml` did not reach Prometheus | `sed -i` writes a new file. The container had only that one file mounted, so it kept the old one | Restart the container after editing a single mounted file |

### What I learned

- An alert needs two tests: one to prove the rule works, and one to prove it sees a real event from the network.
- Binding to 127.0.0.1 plus an SSH tunnel gives me the web pages without opening a port.
- If a push is rejected, stop and look at why. Do not force-push.
- I do not need to fill a 70 GB disk to test a disk alert. `promtool` feeds the rule fake numbers. A good test must also fail when the expectation is wrong.

### Next

- Lab 3: OPNsense firewall.

## Backup

**Goal:** if the old main disk fails, I don't lose the server.

**Status (27 Dec 2026): the first full backup works.** Restoring from it is not tested yet.

| Date | What happened | Log |
|---|---|---|
| 29 Nov | The WD disk failed, and the server would not boot. Rebuilt on the Hitachi disk | [02](docs/02-rebuild-log-2026-11-29.md) |
| 22 Dec | Backup · Day 1: my hard drive died, so I got an SSD | [08](docs/08-backup-log-2026-12-22.md) |
| 27 Dec | Backup · Day 2: the first full backup works, by hand and as a system service | [09](docs/09-backup-log-2026-12-27.md) |

Files: [`backup/`](backup/)

## Safety

No passwords, hardware (MAC) addresses, public IPs or work data are published here.

**3 Dec 2026, privacy fix:** three switch screenshots from 2 Dec (02, 04, 05) showed MAC addresses. I blacked them out and rewrote the repo history, so the old versions are gone too. Commit IDs from before 3 Dec changed. Lesson: check every screenshot for MAC addresses before I commit.
