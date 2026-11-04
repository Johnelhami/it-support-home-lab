# Lab 02: Services, SSH and Firewall

**Status:** Complete (4 Nov 2026) · **VM:** Ubuntu 26.04 LTS in VirtualBox, NAT with port forwarding (host 2222 → 22, 8080 → 80)

Goal: run and secure a remote-access service the way a support or sysadmin team would. Install SSH, switch to key-only login, block everything else with a firewall, and use logs to see who tried to connect.

> Do this lab **before** Lab 03. Lab 03 moves the Ubuntu VM onto the router's internal network.

---

## Part 1: Install the services (Ubuntu VM)

```bash
sudo apt update
sudo apt install -y openssh-server ufw nginx curl
systemctl status ssh --no-pager
systemctl status nginx --no-pager
```

📸 `lab02-01-services-running.png`: both services `active (running)`.

## Part 2: Reach the VM from Windows (port forwarding)

1. Shut down the Ubuntu VM.
2. VirtualBox → Ubuntu VM → **Settings → Network → Adapter 1 (NAT) → Advanced → Port Forwarding**. Add:

| Name | Protocol | Host IP | Host Port | Guest Port |
|---|---|---|---|---|
| ssh | TCP | 127.0.0.1 | 2222 | 22 |
| web | TCP | 127.0.0.1 | 8080 | 80 |

3. Start the VM. In **Windows PowerShell**, replace `YOURUSER` with your Ubuntu username:

```powershell
ssh -p 2222 YOURUSER@127.0.0.1
```

Accept the fingerprint and log in with your password. Type `exit`.

📸 `lab02-02-ssh-login.png`

## Part 3: Key-based login (Windows → Ubuntu)

In **PowerShell**:

```powershell
ssh-keygen -t ed25519 -C "lab-key"
type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh -p 2222 YOURUSER@127.0.0.1 "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
ssh -p 2222 YOURUSER@127.0.0.1
```

The last command should log you in **without asking for the Ubuntu password**. It may ask for the key's passphrase if you set one.

## Part 4: Harden SSH (Ubuntu VM)

Keep your working SSH session open while you do this, so you can't lock yourself out.

```bash
echo -e "PasswordAuthentication no\nPermitRootLogin no" | sudo tee /etc/ssh/sshd_config.d/10-lab-hardening.conf
sudo sshd -t && echo "config OK"
sudo systemctl restart ssh
sudo sshd -T | grep -Ei "passwordauthentication|permitrootlogin"
```

Expected: `passwordauthentication no` and `permitrootlogin no`.

Test from **PowerShell**. The first command must still work; the second must be refused:

```powershell
ssh -p 2222 YOURUSER@127.0.0.1
ssh -p 2222 -o PubkeyAuthentication=no YOURUSER@127.0.0.1
```

📸 `lab02-03-ssh-hardened.png`: the `sshd -T` output plus the refused password login (`Permission denied (publickey)`).

## Part 5: Firewall with UFW (Ubuntu VM)

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow OpenSSH
sudo ufw enable
sudo ufw status verbose
```

Test from **PowerShell**:

```powershell
ssh -p 2222 YOURUSER@127.0.0.1 "echo SSH still works"
curl.exe -m 5 http://127.0.0.1:8080
```

Expected: SSH works and the web request **times out**, because port 80 is blocked.

Now allow the web server and test again:

```bash
sudo ufw allow 80/tcp
sudo ufw status numbered
```

```powershell
curl.exe -m 5 -I http://127.0.0.1:8080
```

Expected: `HTTP/1.1 200 OK` from nginx.

📸 `lab02-04-ufw-blocked.png` (timeout) and `lab02-05-ufw-allowed.png` (200 OK plus the rule list).

## Part 6: Read the logs

Generate a failed login from **PowerShell** with a user that doesn't exist:

```powershell
ssh -p 2222 fakeuser@127.0.0.1
```

Then on the **Ubuntu VM**:

```bash
journalctl -u ssh --since "30 min ago" --no-pager | grep -Ei "invalid user|accepted|failed"
sudo grep -E "UFW BLOCK" /var/log/syslog | tail -n 5   # may be empty if nothing was blocked recently
```

📸 `lab02-06-failed-login.png`: `fakeuser` rejected, real user accepted with key.

## Part 7: System report

```bash
cd ~/it-support-home-lab   # wherever you copied the repo
bash scripts/system-report.sh > lab-02-ubuntu-services/system-report.txt
```

Before committing `system-report.txt`, open it and remove anything personal.

---

## Results

| Test | Expected | Actual | Evidence |
|---|---|---|---|
| ssh and nginx running | `active (running)` | ✅ both active | `screenshots/lab02-01-services-running.png` |
| SSH from Windows with key | Login, no password | ✅ logged in, no password prompt | `screenshots/lab02-02-ssh-login.png` |
| Password-only SSH | `Permission denied (publickey)` | ✅ rejected; `sshd -T`: `passwordauthentication no`, `permitrootlogin no` | `screenshots/lab02-03-ssh-hardened.png` |
| Web on port 80, rule removed | Timeout | ✅ blocked by UFW default-deny | `screenshots/lab02-04-ufw-blocked.png` |
| Web on port 80, rule added | `200 OK` | ✅ `HTTP/1.1 200 OK`, `Server: nginx/1.28.3 (Ubuntu)` | `screenshots/lab02-05-ufw-allowed.png` |
| Unknown user rejected | `Permission denied (publickey)` | ✅ `fakeuser` rejected; key login still works | `screenshots/lab02-06-failed-login.png` |

## Problems I hit and how I fixed them

| Problem | Cause | Fix |
|---|---|---|
| `bash: syntax error near unexpected token '&'` | Ran a Windows PowerShell command inside the Ubuntu terminal | Checked the prompt first: `PS C:\` is Windows, `john@johnubuntu` is Ubuntu |
| `ssh: connect to host 127.0.0.1 port 2222: Connection refused` | Ran `ssh -p 2222 127.0.0.1` from inside Ubuntu, where nothing listens on 2222 | Ran it from Windows, where VirtualBox forwards 2222 to the VM's port 22 |
| `git clone` asked for a username/password | Repository was not public yet; GitHub no longer accepts account passwords for Git | Make the repo public; use SSH keys for pushing |
| `dpkg was interrupted` during `apt` | VM was reset during an earlier install | `sudo dpkg --configure -a`, then reran `apt` |

## What this shows an employer

- Installing and checking Linux services with `apt` and `systemctl`
- Secure remote access: SSH keys, no passwords, no root login
- Default-deny firewall and testing every rule
- Using logs to answer "who tried to log in?"
