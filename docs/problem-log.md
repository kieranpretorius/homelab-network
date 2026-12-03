# Problem log, Lab 1

Every problem I hit in Lab 1, in one place. One line each: what I saw, why, and the fix. Details are in the linked logs.

| # | Date | What I saw | Why | Fix | Log |
|---|---|---|---|---|---|
| 1 | 29 Nov | RHEL would not boot after an update (black screen) | I stopped `dnf` in the middle. A disk also had a hardware fault | Clean reinstall on one disk only | [02](02-rebuild-log-2026-11-29.md) |
| 2 | 30 Nov | Browser says "Not secure" on the switch controller | The controller uses its own (self-signed) certificate | None needed in a home lab | [03](03-unifi-controller-log-2026-11-30.md) |
| 3 | 30 Nov | Warnings in the controller log on first start | Normal on a first start in rootless podman | None needed | [03](03-unifi-controller-log-2026-11-30.md) |
| 4 | 30 Nov | Switch stuck at "Connection Interrupted" | The switch reported to the wrong controller address | Set Inform Host Override, factory reset, adopt again | [03](03-unifi-controller-log-2026-11-30.md) |
| 5 | 30 Nov | SSH to the switch refused with every password | Half-finished adoption left no working login | Same factory reset | [03](03-unifi-controller-log-2026-11-30.md) |
| 6 | 2 Dec | DHCP (dnsmasq) fails at boot, works by hand | It started before the VLAN interfaces existed | `bind-dynamic` instead of `bind-interfaces` | [04](04-firewall-log-2026-12-02.md) |
| 7 | 2 Dec | Security finding: lab VLANs could reach the house network | The "out" policy allowed everything behind zone public | Reject rule for 192.168.1.0/24 | [04](04-firewall-log-2026-12-02.md), [05](05-switch-vlans-log-2026-12-02.md) |
| 8 | 2 Dec | SSH to RHEL dropped 3 times during the first lease | Laptop on Wi-Fi and VLAN 30 at once; firewall blocks SSH from VLAN 30 | Not a fault. Wi-Fi off for tests | [06](06-trunk-cutover-log-2026-12-02.md) |
| 9 | 3 Dec | Ping to the house router shows "0% loss" | The replies are reject messages from RHEL, not from the house router | Not a fault: the block works | [07](07-isolation-tests-log-2026-12-03.md) |
| 10 | 3 Dec | MAC addresses visible in published screenshots | I did not check images before committing | Blacked out, repo history rewritten | [README](../README.md#safety) |

## Known limits (not problems)

- The switch uplink runs at 100 Mbps, because the FRITZ!Box 7430 ports are 100 Mbps. Traffic inside the lab runs at 1 Gbps.
- Test 3 (VLAN 30 to a VLAN 20 device) is not tested yet: I need a second device.
