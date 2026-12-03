# Home lab 1: separate network zones (VLANs) with one Linux router

**In plain words:** I split my home network into separate zones. Lab devices can use the internet, but they cannot reach the house network or my work computer.

**Status (3 Dec 2026):** Lab 1 is at task 4 of 5. 5 of 6 isolation tests pass. One test waits for a second device.

![Ping to the house network is rejected](docs/img/2026-12-03/t4-house-lan-blocked.png)

## How it works

1. One old PC runs Red Hat Enterprise Linux (RHEL). It is the router for all lab zones.
2. A UniFi switch keeps the zones apart. It marks (tags) each zone's traffic with a number.
3. The RHEL firewall decides what each zone may reach: the internet yes, the house network no.

## Zones

| Zone | VLAN | Addresses | Switch port |
|---|---|---|---|
| MGMT (management) | 10 | 10.10.10.0/24 | — |
| LAB | 20 | 10.10.20.0/24 | 6 |
| TEST | 30 | 10.10.30.0/24 | 5 |
| House network | none | 192.168.1.0/24 | 1 (uplink) |

RHEL is on switch port 2 (trunk: carries all zones). The work thin client stays on the home router (FRITZ!Box LAN 1) and is never part of the lab.

## Hardware

- Old desktop PC with one network port, RHEL 9.8
- Ubiquiti UniFi Switch Lite 8 PoE
- FRITZ!Box 7430 (home router in the flat)

## Logs (newest last)

| # | Date | What happened |
|---|---|---|
| [01](docs/01-topology.md) | — | First idea of the network |
| [02](docs/02-rebuild-log-2026-11-29.md) | 29 Nov | Boot broke, clean RHEL reinstall |
| [03](docs/03-unifi-controller-log-2026-11-30.md) | 30 Nov | Switch controller running, switch adopted |
| [04](docs/04-firewall-log-2026-12-02.md) | 2 Dec | Firewall zones, reboot test |
| [05](docs/05-switch-vlans-log-2026-12-02.md) | 2 Dec | House network blocked, zones set up on the switch |
| [06](docs/06-trunk-cutover-log-2026-12-02.md) | 2 Dec (evening) | Router moved to the switch, first device in TEST |
| [07](docs/07-isolation-tests-log-2026-12-03.md) | 3 Dec | Isolation tests: 5 of 6 pass |

## Safety

No passwords, hardware (MAC) addresses, public IPs or work data are published here.

**3 Dec 2026, privacy fix:** three switch screenshots from 2 Dec (02, 04, 05) showed MAC addresses. I blacked them out and rewrote the repo history, so the old versions are gone too. Commit IDs from before 3 Dec changed. Lesson: check every screenshot for MAC addresses before I commit.
