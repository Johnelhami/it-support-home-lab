# IT Support Home Lab

Hands-on labs built on a Windows 11 laptop with Oracle VirtualBox to practise first-line IT support skills: Linux administration, networking (DHCP, DNS, NAT, routing, firewalls) and structured troubleshooting.

**Author:** John Elhami · Kaunas, Lithuania · [LinkedIn](https://linkedin.com/in/johnelhami)

## Labs

| Lab | Topic | Skills | Status |
|---|---|---|---|
| [Lab 01](lab-01-ubuntu-basics/) | Ubuntu VM basics | Users and groups, file permissions, IP/DNS checks, traceroute, lab documentation | Complete |
| [Lab 02](lab-02-ubuntu-services/) | Services, SSH and firewall | SSH key login and hardening, UFW firewall, systemd services, log analysis | Complete |
| [Lab 03](lab-03-openwrt-router/) | Virtual router network | OpenWrt router, DHCP and static leases, local DNS, isolated guest network, firewall rules, 3 troubleshooting tickets | In progress |
| [Lab 04](lab-04-active-directory/) | Active Directory domain controller | Server Core, AD DS, new forest and domain, OU, users and groups, PowerShell administration | In progress |

Status is updated only when the evidence (screenshots and command output) is in the repository.

## Lab network (Lab 03)

```
 Internet
    |
 VirtualBox NAT (10.0.2.0/24)
    |
 [eth1 WAN]  OpenWrt router VM  [eth2 GUEST 192.168.20.1/24] --- guest client (isolated)
    |
 [eth0 LAN 192.168.1.1/24]
    |
 Ubuntu client VM (DHCP, static lease 192.168.1.50)
```

## How I troubleshoot

I work from the bottom of the network stack up and change one thing at a time. See [docs/troubleshooting-method.md](docs/troubleshooting-method.md) and the support tickets in [lab-03-openwrt-router/tickets](lab-03-openwrt-router/tickets/).

## Scripts

- [`scripts/net-check.sh`](scripts/net-check.sh): layered network check (interface → gateway → internet → DNS → HTTP) with a PASS/FAIL summary.
- [`scripts/system-report.sh`](scripts/system-report.sh): one-command system inventory for a Linux machine.

## Environment

- Host: HP laptop, Windows 11, Oracle VirtualBox
- Guests: Ubuntu 26.04 LTS Desktop (client), OpenWrt 25.12 x86-64 (router)
