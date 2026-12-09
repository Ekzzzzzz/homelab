# Chapter 2 · Closing the doors

🌐 [Español](../es/02-cerrar-las-puertas.md) · **English** · [← Contents](../../README.en.md) · [← Chapter 1](01-old-laptop.md)

> **In this chapter:** the old laptop stops accepting passwords over the network, lets in **your** key only, closes every port you don't use and installs its own security patches.
> **Time:** ~1 hour.
> **Risk:** **medium**. A mistake with SSH or the firewall can lock you out of your own server. That's why this chapter is done **by hand, step by step**, always with an emergency exit.

<details>
<summary>📖 Words you'll see in this chapter</summary>

| Word | What it is, simply |
|---|---|
| **SSH key** | A pair of files: a **private** one that never leaves your computer, and a **public** one you give to the server. Like a lock only your key opens, and nobody can "guess" it |
| **Port** | A numbered door on the server. SSH uses 22; DNS, 53 |
| **Firewall** (`ufw`) | The doorman: decides who may knock on each door |
| **Local network** | The machines connected to your router (at home). Written as `192.168.X.0/24`, where `X` is your network's number |
| **`root`** | The user that can do **everything**. That's why it's the one attackers try first |

</details>

## 🤔 Why

Think of the server as **your house**. In chapter 1 you checked it isn't falling apart. Now it's time to **close the doors**:

- **The front door (SSH)** opens with a password today. A password can be guessed, stolen or tried millions of times. A **key** can't.
- **The windows (the ports)**: every program you install can open one. The firewall is the doorman who only lets in what you say, and only from your network.
- **Maintenance (the patches)**: new flaws are found every week. The server installs its security patches on its own, without waiting for you to remember.

## 🧰 What you need

- [ ] [Chapter 1](01-old-laptop.md) done: the laptop running Debian, on a network cable.
- [ ] **Another computer** (yours) on the same network, with a terminal: Linux, Mac or Windows (PowerShell already has `ssh`).
- [ ] 🛟 **Your emergency exit:** the laptop's own keyboard and screen. Everything in this chapter changes **only** what comes in over the network; sitting at the laptop, your user and password keep working. If something goes wrong, lift the lid and undo it there.

---

## Step 1 · The check-up (read-only)

```bash
cd homelab
sudo ./scripts/doors.sh
```

This script **never changes anything**; it doesn't even have an `--apply`. It tells you how the doors are today. On a fresh Debian install you'll see almost everything in 🔴 or 🟡: that's normal, it's what this chapter is for. Run it again at the end: everything should be ✅.

---

## Step 2 · Your key

**On your computer** (not the server), create a key if you don't have one yet:

```bash
ssh-keygen -t ed25519 -C "my-laptop"
```

It asks for a **passphrase** to protect the key: set one. That way, if your computer is stolen, the key alone is useless.

Now copy the **public** part to the server (replace `user` and `SERVER-IP`; you can see the IP on the laptop with `ip -br a`):

```bash
ssh-copy-id -i ~/.ssh/id_ed25519.pub user@SERVER-IP
```

> ⚠️ **The first time it asks "Are you sure you want to continue connecting?"** and shows a **fingerprint** (`SHA256:…`). Before answering `yes`, compare it with the real one. Look it up **on the laptop's own screen**:
> ```bash
> ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
> ```
> If they match, `yes`. If they don't, **stop**: someone could be in the middle.

✅ **Check:** `ssh user@SERVER-IP` gets in **without asking for the server's password** (only your key's passphrase, if you set one).
↩️ **Undo:** on the server, delete your key's line in `~/.ssh/authorized_keys`.

---

## Step 3 · No more passwords

> 🔐 **The padlock rule:** *a padlock is only useful if you're sure your key opens it.* Don't go on if step 2 didn't work.

On the server, create this file (replace `user` with yours):

```bash
sudo nano /etc/ssh/sshd_config.d/10-doors.conf
```

```text
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
PubkeyAuthentication yes
AllowUsers user
```

| Line | What it does |
|---|---|
| `PasswordAuthentication no` | Nobody logs in with a password over the network |
| `KbdInteractiveAuthentication no` | Closes the "other" way of typing a password |
| `PermitRootLogin no` | `root` can't log in over the network, not even with a key |
| `AllowUsers user` | Only your user may even try to log in |

> 💡 **Why a new file instead of editing `sshd_config`?** Debian reads the `sshd_config.d/` folder first, and in SSH **the first value read wins**. Your file rules, the original stays untouched, and undoing it is just deleting yours.

Before applying, **check for errors**:

```bash
sudo sshd -t                   # silence means it's fine
sudo systemctl reload ssh      # applies without dropping your session
```

✅ **Check** from your computer, **in a new terminal** (keep the old one open: it's your second emergency exit):

```bash
ssh user@SERVER-IP                               # gets in with the key
ssh -o PubkeyAuthentication=no user@SERVER-IP    # must say "Permission denied (publickey)"
```

That "Permission denied" is the good news: **without your key, nobody gets in**.

↩️ **Undo** (from the old terminal or at the laptop):
```bash
sudo rm /etc/ssh/sshd_config.d/10-doors.conf && sudo systemctl reload ssh
```

---

## Step 4 · The doorman (firewall)

```bash
sudo apt install --no-install-recommends ufw
sudo ufw default deny incoming      # by default, nobody gets in
sudo ufw default allow outgoing     # the server may go out (updates, etc.)
sudo ufw allow from 192.168.X.0/24 to any port 22 proto tcp    # SSH, only from your network
sudo ufw enable
```

> ⚠️ **Order matters.** Allow SSH first and **then** enable it. The other way round, the doorman slams the door in your own face.

Replace `192.168.X.0/24` with your network: if the server's IP is `192.168.X.50`, your network is `192.168.X.0/24` (the same, ending in `0/24`).

Later on, each chapter that installs something will add **its own** rule (for example, DNS in chapter 3), always limited to your network.

✅ **Check:**
```bash
sudo ufw status verbose     # "Status: active", "deny (incoming)" and your port 22 rule
```
And from your computer, `ssh` still gets in.

↩️ **Undo:** `sudo ufw disable` (turns the doorman off; the rules are kept).

---

## Step 5 · Automatic security patches

```bash
sudo apt install --no-install-recommends unattended-upgrades apt-listchanges
sudo dpkg-reconfigure -plow unattended-upgrades     # answer "Yes"
sudo unattended-upgrade --dry-run                    # a rehearsal: installs nothing
```

By default on Debian, this installs **Debian stable's fixes and security patches** (never new versions of programs) and **doesn't reboot** the server on its own. That's what we want: fixes without surprises.

✅ **Check:** `cat /etc/apt/apt.conf.d/20auto-upgrades` shows both lines with `"1"`.
↩️ **Undo:** `sudo dpkg-reconfigure -plow unattended-upgrades` and answer "No".

---

## Step 6 · Cable yes, Wi-Fi no

If you installed Debian over Wi-Fi, the installer left **your Wi-Fi password written in plain text** in `/etc/network/interfaces`. Anyone who reads that file sees it. The step 1 check-up warns you if it's there (without showing it).

With the cable plugged in, open the file:

```bash
sudo cp -a /etc/network/interfaces /etc/network/interfaces.bak     # back it up first
sudo nano /etc/network/interfaces
```

- **Delete every line of the Wi-Fi interface** (the one starting with `wl`, e.g. `wlo1`), including `wpa-ssid` and `wpa-psk`.
- **Keep the cable one** (starting with `en` or `eth`):

```text
allow-hotplug enp3s0
iface enp3s0 inet dhcp
```

```bash
sudo reboot
```

> 💡 To give the server the same IP every time, the simplest way is a **DHCP reservation on your router**: you tell the router "always give this computer this IP".

✅ **Check:** after the reboot, `ip -br a` shows the cable with an IP and the Wi-Fi `DOWN`. And `sudo ./scripts/doors.sh` no longer warns about the password.
↩️ **Undo:** `sudo cp -a /etc/network/interfaces.bak /etc/network/interfaces && sudo reboot`

> 🔑 **And change your Wi-Fi password** if the file was on a disk someone else could read (for example, if the laptop belonged to someone else or you're giving it away).

---

## ✅ By the end of this chapter

Run the check-up again:

```bash
sudo ./scripts/doors.sh
```

- [ ] SSH: ✅ no passwords, ✅ no `root`, ✅ only your user.
- [ ] Firewall: ✅ active and ✅ incoming denied by default.
- [ ] ✅ Automatic security patches.
- [ ] ✅ No Wi-Fi password stored.

This is what it showed on this laptop on December 9:

```text
doors.sh --check (read-only: nothing is changed)

SSH
  ✅ Passwords are not accepted (keys only).
  ✅ Keyboard-interactive login is off.
  ✅ root cannot log in over SSH.
  ✅ Only these users may log in: ekz
  • ekz has 1 authorized key(s).

Firewall
  ✅ ufw is active.
  ✅ Incoming: denied by default.

Listening ports
  • Listening on all interfaces (the firewall decides who gets in):
      tcp 22
      udp 21027
      tcp 22000
      udp 22000

Security updates
  ✅ Automatic security updates are on.

Wi-Fi
  ✅ No Wi-Fi password in /etc/network/interfaces.
```

> 💡 **What about those ports?** `22` is SSH. `22000` and `21027` belong to **Syncthing**, which copies files between the machines at home (coming in a later chapter). A program **listening** doesn't mean anyone can get in: with `Incoming: denied by default`, the firewall only lets through what you allowed.

## 🧠 What I learned

- **Always leave an emergency door open** before closing another: the old terminal, the laptop's keyboard.
- **Check before you apply:** `sshd -t` takes a second and saves you from being locked out.
- **A "Permission denied" is also a passing test.** Proving something *doesn't* work matters as much as proving it does.

**Next →** Chapter 3 · The home's DNS with ad blocking *(coming soon)*.
