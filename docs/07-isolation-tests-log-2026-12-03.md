# Home lab 1 · Day 4 (3 Dec): my lab can't reach my house network

**In plain words:** I split my home network into separate parts (VLANs). Today I checked that the walls work. A device in the TEST part can use the internet, but it cannot reach the house network. The work computer still works as before.

**Video:** [Home lab 1 · Day 4: my lab can't reach my house network](https://www.youtube.com/watch?v=lVrI1DsqpL4)  
**Part 2 (timelapse):** [Home lab 1 · Day 4, part 2: switch off the desk, onto the wall](https://www.youtube.com/shorts/VDUN0PI5L0U)

## Result

| Passed | Not tested yet |
|---|---|
| 5 of 6 tests | Test 3: TEST (VLAN 30) to a device in LAB (VLAN 20). I have no second device yet |

## Setup

- Laptop on switch port 5 (TEST, VLAN 30), unless the table says port 6 (LAB, VLAN 20).
- Laptop Wi-Fi OFF during all tests. If Wi-Fi is on, pings can go out over Wi-Fi and the test is false.
- All commands run in Windows PowerShell on the laptop.

## Tests

| # | Test | From | Command | Expected | Result | Proof |
|---|------|------|---------|----------|--------|-------|
| 0 | Laptop gets a TEST address | Port 5 | `ipconfig` | 10.10.30.x, Wi-Fi off | PASS: 10.10.30.179, gateway 10.10.30.1 | [t0](img/2026-12-03/t0-vlan30-lease.png) |
| 1 | Internet | VLAN 30 | `ping -n 4 1.1.1.1` | Replies | PASS: 4/4, avg 21 ms | [t1](img/2026-12-03/t1-t2-internet-dns.png) |
| 2 | DNS (names to addresses) | VLAN 30 | `nslookup example.com` | Resolves | PASS: answered by 10.10.30.1 | [t2](img/2026-12-03/t1-t2-internet-dns.png) |
| 3 | TEST to a LAB device | VLAN 30 | `ping 10.10.20.x` | Blocked | NOT TESTED: no second device | — |
| 4 | TEST to the house network | VLAN 30 | `ping -n 4 192.168.1.1` | Blocked | PASS: rejected by 10.10.30.1 | [t4](img/2026-12-03/t4-house-lan-blocked.png) |
| 5 | LAB address + internet | Port 6 | `ipconfig`, `ping -n 4 1.1.1.1` | 10.10.20.x + replies | PASS: 10.10.20.179, 4/4, avg 25 ms | [lease](img/2026-12-03/t5-vlan20-lease.png), [ping](img/2026-12-03/t5-vlan20-internet.png) |
| 6 | Work thin client | FRITZ!Box LAN 1 | Normal use | No change | PASS: works as before | No photo (work device) |

## Test 4: why "0% loss" is a pass

![Ping to the house network is rejected](img/2026-12-03/t4-house-lan-blocked.png)

Windows shows "0% loss", but read who answers. The replies come from **10.10.30.1** (the RHEL router), not from 192.168.1.1. "Destination port unreachable" is the firewall's reject message. The ping never reaches the house network, so the wall works.

## Lessons

**Lesson 13: read who answers, not only the loss number.** A reply can come from the firewall that blocks you.

Wi-Fi was off for every test, because of lesson 12 in [06](06-trunk-cutover-log-2026-12-02.md).

## Next (task 5/5)

1. Get a second device for port 6 and run test 3.
2. Write the Lab 1 README: outcome line, this table, one diagram.
