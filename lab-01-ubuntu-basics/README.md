# Lab 01: Ubuntu VM Basics

**Status:** Complete (July 2026)

Set up an Ubuntu virtual machine in Oracle VirtualBox on a Windows 11 host and practised basic Linux administration, network checks and documentation.

## Environment

| Item | Value |
|---|---|
| Host | Windows 11 laptop |
| Hypervisor | Oracle VirtualBox |
| Guest | Ubuntu Desktop |
| Network | VirtualBox NAT (gateway 10.0.2.2) |
| Lab folder | `~/systemintegration-lab/` with `logs/`, `network/`, `permissions/`, `users/` |

## 1. System and network information

Recorded disk usage, network interfaces, the private IPv4 address, IPv6 information and the active VirtualBox adapter.

Evidence: [`03-system-information.png`](screenshots/03-system-information.png)

## 2. Users and groups

```bash
sudo groupadd itlab
sudo adduser labuser
sudo usermod -aG itlab labuser
sudo usermod -aG itlab "$USER"
sudo usermod -c "Lab User" labuser
id labuser
getent passwd labuser
getent group itlab
```

Result: `labuser` (uid 1002) is a member of `itlab` (gid 1001); `itlab` contains `labuser` and my admin account.

Evidence: [`04-user-and-group-created-safe.png`](screenshots/04-user-and-group-created-safe.png)

## 3. File ownership and permissions

```bash
cd ~/systemintegration-lab
touch permissions/access-test.txt
sudo chown "$USER":itlab permissions/access-test.txt
chmod 640 permissions/access-test.txt
ls -l permissions/access-test.txt
stat permissions/access-test.txt
```

Result: `-rw-r----- owner:itlab`, mode `0640`. The owner can read and write, the `itlab` group can read, everyone else has no access.

Evidence: [`05-file-permissions-corrected.png`](screenshots/05-file-permissions-corrected.png)

## 4. Network diagnostics

```bash
nslookup google.com
traceroute -m 8 google.com
```

Result: DNS returned IPv4 and IPv6 addresses for google.com. Traceroute showed the first hop is the VirtualBox NAT gateway `10.0.2.2`, which confirms traffic leaves the VM through NAT.

Evidence: [`06-network-diagnostics.png`](screenshots/06-network-diagnostics.png)

## 5. Documentation

Kept a lab log of problems, fixes and lessons learned, and organised the work into folders.

Evidence: [`07-linux-lab-log.png`](screenshots/07-linux-lab-log.png)

## Problems I hit and how I fixed them

| Problem | Cause | Fix |
|---|---|---|
| Ubuntu desktop display was unusable | Virtual graphics settings | Corrected the VM's graphics configuration |
| `chown` failed | I typed the username incorrectly | Used `$USER` instead of typing the name |
| The account description showed my phone number | Personal data entered during `adduser` | Replaced it with `usermod -c "Lab User"`; kept only sanitised screenshots |

## What I learned

- How Linux users, groups, `chmod` and `chown` control access
- How to read IP addresses and routes, and test connectivity separately from DNS
- To remove personal data before publishing technical evidence
