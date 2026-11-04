# My Troubleshooting Method

1. **Get the symptom in the user's words.** What do they expect, what happens instead, since when, and what changed?
2. **Reproduce it.** If I can't reproduce it, I collect more detail before changing anything.
3. **Work up the stack, client side first.** The first failing layer is where I look.
4. **Change one thing at a time** and re-run the same test after each change.
5. **Verify with the user's original action**, not only with my own test.
6. **Write it down:** symptom, evidence, root cause, fix and verification.

## Network check order

| Step | Command (Linux) | If it fails, suspect |
|---|---|---|
| 1. Interface has an IPv4 address | `ip -br address` | Cable/adapter, DHCP server, DHCP disabled |
| 2. Default route exists | `ip route` | DHCP options, wrong static config |
| 3. Gateway answers | `ping -c 3 <gateway>` | Router down, wrong network, firewall |
| 4. Internet by IP | `ping -c 3 1.1.1.1` | Router WAN down, ISP, upstream firewall |
| 5. DNS resolves | `getent hosts example.com` | DNS server down or wrong DNS setting |
| 6. Web works | `curl -I https://example.com` | Proxy, firewall rule, the site itself |

`scripts/net-check.sh` runs these steps in order.

## Permission check order

```bash
whoami && id
ls -ld /path/to/dir
ls -l /path/to/file
namei -l /path/to/file   # permissions on every directory in the path
```

Never use `chmod 777` as a fix. Find the missing permission and grant only that.
