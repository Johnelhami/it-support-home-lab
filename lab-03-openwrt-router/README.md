# Lab 03: Virtual Router Network with OpenWrt

**Status:** In progress · **Time:** 6–8 hours over 2–3 sessions · **Router OS:** OpenWrt 25.12.6 (x86-64)

Goal: build a small office network inside VirtualBox. An OpenWrt router VM hands out IP addresses (DHCP), answers DNS, separates an isolated guest network and enforces firewall rules. An Ubuntu client sits behind it. Then I break the network on purpose three times and fix it like a support ticket.

Why OpenWrt: it is a real router operating system used on commercial hardware, and it has the same building blocks as business routers (interfaces, DHCP, DNS, firewall zones, VPN).

```
 Internet
    |
 VirtualBox NAT ---- [eth1 WAN, DHCP 10.0.2.x]
                         OpenWrt router VM
 lab-lan  ---------- [eth0 LAN 192.168.1.1/24]   ---- Ubuntu client (192.168.1.50)
 lab-guest --------- [eth2 GUEST 192.168.20.1/24] ---- guest test (isolated)
```

---

## Part 1: Build the router VM (Windows)

1. Download **`openwrt-25.12.6-x86-64-generic-ext4-combined.img.gz`** and the `sha256sums` file from
   https://downloads.openwrt.org/releases/25.12.6/targets/x86/64/
2. Check the download in **PowerShell** and compare the hash with the line for that file in `sha256sums`:

```powershell
cd $env:USERPROFILE\Downloads
Get-FileHash .\openwrt-25.12.6-x86-64-generic-ext4-combined.img.gz -Algorithm SHA256
```

3. Extract the `.img` file with 7-Zip (right-click → 7-Zip → Extract Here). A "data after the end of the payload" warning is normal for OpenWrt images.
4. Convert it to a VirtualBox disk:

```powershell
& "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" convertfromraw .\openwrt-25.12.6-x86-64-generic-ext4-combined.img .\openwrt-router.vdi --format VDI
```

5. VirtualBox → **New**:
   - Name: `openwrt-router` · Type: Linux · Version: Other Linux (64-bit)
   - Memory: 256 MB · CPUs: 1
   - Hard disk: **Use an existing virtual hard disk** → `openwrt-router.vdi`
   - If the wizard enables EFI, untick it (Settings → System → Enable EFI off). This image is for BIOS boot.
6. **Settings → Network** (VM powered off):

| Adapter | Attached to | Name | Becomes in OpenWrt |
|---|---|---|---|
| 1 | Internal Network | `lab-lan` | `eth0` → LAN |
| 2 | NAT | — | `eth1` → WAN |
| 3 | Internal Network | `lab-guest` | `eth2` → guest (used in Part 5) |

7. Start the VM. When the text stops scrolling, press **Enter** to get the `root@OpenWrt:~#` prompt.

## Part 2: First checks on the router (OpenWrt console)

```sh
passwd                     # set a root password
cat /etc/openwrt_release
ip -br address
ifstatus wan | grep -A3 '"ipv4-address"'
ping -c 3 1.1.1.1
ping -c 3 openwrt.org
```

Expected: `br-lan` = `192.168.1.1/24`, WAN has a `10.0.2.x` address, both pings succeed.

📸 `lab03-01-router-first-boot.png`

## Part 3: Connect the Ubuntu client

1. Shut down Ubuntu. Settings → Network → Adapter 1 → **Internal Network**, name **`lab-lan`**. (Port forwarding from Lab 02 is ignored on an internal network; that's expected.)
2. Start Ubuntu and get this repository's scripts into the VM:

```bash
sudo apt install -y git curl
git clone https://github.com/Johnelhami/it-support-home-lab.git
cd it-support-home-lab
```

Then run:

```bash
ip -br address
ip route
resolvectl status | grep -A2 "Current DNS"
bash scripts/net-check.sh
```

Expected: an address in `192.168.1.100–250`, default route via `192.168.1.1`, DNS `192.168.1.1`, and all checks **PASS**.

3. Open Firefox at **http://192.168.1.1** and log in to LuCI (the web interface) with the root password.
4. From Ubuntu, open an SSH session to the router (you'll use this from now on):

```bash
ssh root@192.168.1.1
```

📸 `lab03-02-client-dhcp.png` (net-check output) and `lab03-03-luci-status.png` (LuCI Status → Overview)

## Part 4: DHCP static lease and local DNS (router)

Find the Ubuntu VM's MAC address with `ip link` on Ubuntu (the `link/ether` value). Then on the **router**:

```sh
# Static lease: Ubuntu client always gets 192.168.1.50
uci add dhcp host
uci set dhcp.@host[-1].name='ubuntu-client'
uci set dhcp.@host[-1].mac='08:00:27:XX:XX:XX'   # your MAC
uci set dhcp.@host[-1].ip='192.168.1.50'

# Local DNS record: fileserver.lan -> 192.168.1.50
uci add dhcp domain
uci set dhcp.@domain[-1].name='fileserver.lan'
uci set dhcp.@domain[-1].ip='192.168.1.50'

uci commit dhcp
service dnsmasq restart
cat /tmp/dhcp.leases
```

On **Ubuntu**, renew the lease and test:

```bash
nmcli -t -f NAME connection show --active          # note the connection name
sudo nmcli connection down "Wired connection 1" && sudo nmcli connection up "Wired connection 1"
ip -br address                                     # expect 192.168.1.50
getent hosts fileserver.lan                        # expect 192.168.1.50
getent hosts ubuntu-client.lan                     # dnsmasq also registers the hostname
```

📸 `lab03-04-static-lease-dns.png`

## Part 5: Isolated guest network (router)

Business rule: guests get internet access only. They can't reach the router's admin pages or the office LAN.

```sh
# Interface
uci set network.guest=interface
uci set network.guest.proto='static'
uci set network.guest.device='eth2'
uci set network.guest.ipaddr='192.168.20.1'
uci set network.guest.netmask='255.255.255.0'

# DHCP for guests
uci set dhcp.guest=dhcp
uci set dhcp.guest.interface='guest'
uci set dhcp.guest.start='100'
uci set dhcp.guest.limit='50'
uci set dhcp.guest.leasetime='2h'

# Firewall zone: block access to the router and the LAN
uci add firewall zone
uci set firewall.@zone[-1].name='guest'
uci add_list firewall.@zone[-1].network='guest'
uci set firewall.@zone[-1].input='REJECT'
uci set firewall.@zone[-1].output='ACCEPT'
uci set firewall.@zone[-1].forward='REJECT'

# Guests may go to the internet
uci add firewall forwarding
uci set firewall.@forwarding[-1].src='guest'
uci set firewall.@forwarding[-1].dest='wan'

# But they still need DHCP and DNS from the router
uci add firewall rule
uci set firewall.@rule[-1].name='Allow-Guest-DHCP'
uci set firewall.@rule[-1].src='guest'
uci set firewall.@rule[-1].proto='udp'
uci set firewall.@rule[-1].dest_port='67-68'
uci set firewall.@rule[-1].target='ACCEPT'

uci add firewall rule
uci set firewall.@rule[-1].name='Allow-Guest-DNS'
uci set firewall.@rule[-1].src='guest'
uci add_list firewall.@rule[-1].proto='tcp'
uci add_list firewall.@rule[-1].proto='udp'
uci set firewall.@rule[-1].dest_port='53'
uci set firewall.@rule[-1].target='ACCEPT'

uci commit
service network restart
service dnsmasq restart
service firewall restart
```

**Test:** shut down Ubuntu, move its Adapter 1 to Internal Network **`lab-guest`**, and start it.

```bash
ip -br address                         # expect 192.168.20.1xx
ping -c 3 1.1.1.1                      # expect PASS (internet)
getent hosts openwrt.org               # expect PASS (DNS works)
curl -m 5 -I http://192.168.20.1       # expect FAIL (router admin blocked)
curl -m 5 -I http://192.168.1.1        # expect FAIL (LAN blocked)
```

Fill in the table, then move Ubuntu back to **`lab-lan`**.

| Test from guest | Expected | Actual |
|---|---|---|
| Gets a 192.168.20.x address | Yes | |
| Internet by IP | PASS | |
| DNS | PASS | |
| Router admin page | Blocked | |
| LAN (192.168.1.1) | Blocked | |

📸 `lab03-05-guest-isolation.png`

## Part 6: Firewall rule that blocks a service (router)

Business rule: block plain HTTP (port 80) from the LAN to the internet; HTTPS stays allowed.

```sh
uci add firewall rule
uci set firewall.@rule[-1].name='Block-LAN-HTTP'
uci set firewall.@rule[-1].src='lan'
uci set firewall.@rule[-1].dest='wan'
uci set firewall.@rule[-1].proto='tcp'
uci set firewall.@rule[-1].dest_port='80'
uci set firewall.@rule[-1].target='REJECT'
uci commit firewall
service firewall restart
```

On **Ubuntu** (on `lab-lan`):

```bash
curl -m 5 -I http://example.com    # expect: connection refused/failed
curl -m 5 -I https://example.com   # expect: HTTP/2 200
```

📸 `lab03-06-firewall-rule.png`. Then remove the rule: LuCI → Network → Firewall → Traffic Rules → delete `Block-LAN-HTTP` → Save & Apply.

## Part 7: Break and fix: three support tickets

For each ticket: **break** it on the router, investigate **only from the Ubuntu client first** (as if you were the user's support agent), then confirm on the router, fix it and verify. Write it up with [`tickets/TICKET-TEMPLATE.md`](tickets/TICKET-TEMPLATE.md).

| Ticket | User says | How to break it (router) | How to fix it |
|---|---|---|---|
| 001 | "Websites don't open, but Teams calls work" | `service dnsmasq stop` | `service dnsmasq start` |
| 002 | "My PC has no network after restart" | `uci set dhcp.lan.ignore='1'; uci commit dhcp; service dnsmasq restart`, then renew the lease on Ubuntu | `uci delete dhcp.lan.ignore; uci commit dhcp; service dnsmasq restart` |
| 003 | "Nothing on the internet works" | VirtualBox → router → Settings → Network → Adapter 2 → Advanced → untick **Cable Connected** (works while running) | Tick it again; on the router run `ifup wan` if needed |

Run `bash scripts/net-check.sh` first in every ticket. Its first FAIL tells you which layer is broken.

📸 One screenshot per ticket showing the failing check and the passing check after the fix.

## Part 8 (optional): WireGuard VPN

Only after Parts 1–7 are done. On the router:

```sh
apk update
apk add wireguard-tools luci-proto-wireguard
```

Then create a WireGuard interface in LuCI and connect from the Windows host (WireGuard for Windows) through a VirtualBox NAT port forward on Adapter 2 (UDP 51820 → 51820). Document it as Lab 04 if you complete it.

---

## Back up the router config

```sh
sysupgrade -b /tmp/backup-$(date +%F).tar.gz
```

Copy the key settings into this folder for review: run `uci export network`, `uci export dhcp` and `uci export firewall`, save the output as `config/*.txt`, and **remove passwords and keys** before committing.

## What this shows an employer

- Configuring a real router OS: interfaces, DHCP, static leases, local DNS
- Network segmentation with firewall zones (guest isolation)
- Writing and testing firewall rules
- Structured troubleshooting written up as support tickets
