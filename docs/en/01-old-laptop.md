# Chapter 1 · The old laptop: is it still good for anything?

🌐 [Español](../es/01-laptop-vieja.md) · **English** · [← Contents](../../README.en.md)

> **In this chapter:** a 2010 laptop (2-core Celeron, 2 GB of RAM, a 320 GB spinning disk and **no battery**) goes from a forgotten drawer to a server that works 24/7 with the lid closed.
> **Time:** ~1 hour, plus the disk's long self-test (1–2 hours, runs on its own).
> **Risk:** low. Step 1 only reads. Steps 2–4 change one file each, and each one comes with its undo.

<p align="center"><img src="../img/01-laptop-tapa.jpg" width="420" alt="The Presario laptop working with its lid propped almost closed, on top of the other PC"></p>
<p align="center"><sub>The laptop at work, lid propped (why, in step 3).</sub></p>

<details>
<summary>📖 Words you'll see in this chapter (open me if any sounds strange)</summary>

| Word | What it is, simply |
|---|---|
| **Server** | A computer that works for other computers, all day, with nobody sitting at it |
| **SSH** | Driving the laptop from another computer by typing commands, like a remote control |
| **SMART** | The "medical record" every disk keeps about itself: hours of use, errors, temperature |
| **Sector** | The smallest piece of the disk where data is stored. A "pending" sector is one that couldn't be read |
| **Head** | The needle that reads the disk, like a record player's. When the disk rests, it "parks" it |
| **APM** | The disk's power saving: how much it should rest |
| **`sudo`** | "Do it as administrator". It asks for your password |

</details>

## 🤔 Why

An old laptop is like **a car that sat in the garage for years**. It may be perfectly fine for a daily commute, but before a long trip you check the tyres, the oil and the battery. Same here: before putting it to work day and night, you measure **with data** whether it can take it, instead of guessing.

And be careful with what you ask of it. This machine will **not** run databases or containers. Its job is light and constant: the home's DNS (with ad blocking), receiving backups and watching the other machines. For that, 2 GB is plenty: it idles at **~500 MiB**.

## 🧰 What you need

- [ ] The laptop running **Debian 13 without a desktop**, reachable over SSH (minimal install: only "SSH server" and "standard system utilities").
- [ ] A network cable. An old laptop's Wi-Fi is slow and drops; a cable doesn't.
- [ ] `smartmontools`, to read the disk's health:
  ```bash
  sudo apt install --no-install-recommends smartmontools
  ```
  > 💡 `--no-install-recommends` stops `apt` from pulling "recommended" packages. Without it, another install on this same server dragged in **111 graphical packages** nobody needed.
- [ ] This repo, **read before you run it**: `git clone` it and open `scripts/old-laptop.sh` in your editor. It's ~300 commented lines. No `curl | bash`.

---

## Step 1 · The check-up (read-only)

```bash
cd homelab
sudo ./scripts/old-laptop.sh --check
```

Without `--apply`, the script **changes nothing**: it only reads and reports. This is what it found on this laptop on audit day *(the script didn't exist yet that day: this output was put together from the real values measured by hand; the script's real output, a month later, is at the end of the chapter)*:

```text
Machine
  • Model: Presario CQ42 Notebook PC
  🟡 CPU level: x86-64-v1 only. Check every program/image before installing it (many need v2).
  ✅ RAM: 1876 MiB

Power
  🔴 BAT0: 0% and 'Not charging'. Probably dead: consider removing it (old lithium cells can swell).

Lid
  🟡 Closing the lid may suspend the machine. Fix: sudo ./scripts/old-laptop.sh --apply lid

Disks
  • /dev/sda: spinning disk (HDD)
  •     PASSED
  •     Power-on hours: 8396
  🔴    Bad sectors: reallocated=0 pending=1 offline=0. Never the ONLY copy of anything.
  •     Head load cycles: 923601 (measure the rate: see the guide, step 4)
  •     APM: 128 (minimum power consumption without standby)
```

**How to read it:**

| Line | What it means | What to do |
|---|---|---|
| `CPU level: x86-64-v1` | The CPU lacks instructions like SSE4.2 or POPCNT. Some programs and container images are now built for **v2 or newer** and won't even start here | Before installing anything, check whether it needs x86-64-v2 |
| `BAT0: 0% · Not charging` | The battery is dead: it never charges | Step 2 |
| `Closing the lid may suspend` | Close the lid and the server goes to sleep | Step 3 |
| `PASSED` | The disk says it's fine… but that's its own opinion | Look at the next two lines |
| `pending=1` | A sector the disk couldn't read, waiting to be replaced | **Never** keep the only copy of anything here. Step 5 (optional) |
| `Power-on hours: 8396` | Hours it has been **switched on** in its whole life | Compare it with its age (see below) |
| `Head load cycles: 923601` | Times the head has "parked". It's mechanical wear | Step 4 |

> 💡 **Old is not the same as worn out.** This disk was **16 years old**, but had only **8,396 hours powered on**: about **350 days** in its whole life. It spent most of its time in a drawer. That's why measuring matters: age is scary, but what tells you whether a disk will last is its hours, its bad sectors and its head cycles.

✅ **Check:** the check-up finishes without errors and you know which lines are 🟡 or 🔴.
↩️ **Undo:** nothing to undo: it only read.

---

## Step 2 · No battery

A dead old lithium battery **is no backup** and, worse, **it can swell**. If the check says `0%` and `Not charging`, shut the laptop down, unplug it and take the battery out.

| | |
|---|---|
| <img src="../img/01-hueco-bateria.jpg" alt="The empty battery bay on the bottom of the laptop"> | <img src="../img/01-sin-bateria-encendida.jpg" alt="The laptop with no battery, plugged in, blue power light on"> |
| The battery bay, empty | No battery, plugged in and running (the blue light) |

<sub>The labels with the serial number are covered on purpose.</sub>

The consequence, to learn by heart: **without a battery, unplugging is a power cut**. In this server's first week there were **4 hard power-offs**. None were failures: someone unplugged it to move it.

```bash
sudo poweroff     # ALWAYS before unplugging it
```

✅ **Check:** after a reboot, `last -x reboot shutdown | head` shows a `shutdown` before each `reboot`. If you see `crash`, it lost power.
↩️ **Undo:** put the battery back (if it isn't swollen).

> 🔋 **Still missing:** a blackout is still a hard power-off. The real fix is a UPS with NUT, which tells the server to shut down cleanly. It's under [What's still missing](../../README.en.md#-whats-still-missing).

---

## Step 3 · Working with the lid closed

By default, closing the lid suspends the laptop, and a sleeping server is useless. `systemd-logind` decides what the lid does; you tell it to ignore it:

```bash
sudo ./scripts/old-laptop.sh --apply lid
```

The script **shows you the file before writing it** and asks. It creates `/etc/systemd/logind.conf.d/lid.conf`:

```ini
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
```

> 💡 **Why a `.conf.d` folder and not the main file?** Because an update may replace `/etc/systemd/logind.conf`, but it leaves the files in `logind.conf.d/` alone. It's like sticking your note on a post-it over the manual instead of writing on the manual.

✅ **Check:** close the lid, wait a minute and SSH in from another machine. If you get in, it worked.
↩️ **Undo:** `sudo rm /etc/systemd/logind.conf.d/lid.conf && sudo systemctl restart systemd-logind`

<details>
<summary>🌡️ The magnet trick (closed lid = more heat)</summary>

With the lid closed, the laptop breathes worse. This disk's SMART history showed it had once gone past its temperature limit (estimated: ~67 °C).

The fix was free: the laptop doesn't know the lid's angle, only whether a **magnet** is near the sensor. Propping the lid **almost closed**, right where the magnet already turns the screen off, kills the backlight (less heat) and lets air in.

```bash
sudo smartctl -A /dev/sda | grep -i temp     # the disk's temperature, right now
```

With the lid propped, this disk runs at 44–46 °C.
</details>

---

## Step 4 · Stop the disk from wearing itself out

Laptop disks **park their head** when idle for a few seconds, to save battery. On a laptop on the move, that makes sense. On a server that writes a log line every few seconds, the head goes in and out **non-stop**.

**Measure before changing anything** (takes 60 seconds and only reads):

```bash
sudo ./scripts/old-laptop.sh --measure /dev/sda
```

This disk did **6 cycles in 60 s**: about **8,300 a day**, almost **3 million a year**. It was already at **980,000**. (Vendors usually talk about a few hundred thousand over the disk's whole life.)

The cause is **APM** (the disk's power management), set to **128**. At **254** the disk favours performance and stops parking the head. The disk forgets the value when powered off, so the script creates a service that sets it again on every boot:

```bash
ls -l /dev/disk/by-id/ | grep -v part      # your disk's stable name
sudo ./scripts/old-laptop.sh --apply apm /dev/disk/by-id/ata-YOUR_DISK
```

> 💡 **Why `/dev/disk/by-id/…` and not `/dev/sda`?** Because `sda` can change name if a USB stick is plugged in at boot. The `by-id` name carries the model and serial number: it always points to the same disk. The script accepts nothing else.

✅ **Check:**
- `sudo smartctl -g apm /dev/sda` → should say `254`;
- measure again with `--measure`: **0 cycles in 60 s**. Here, over the next 16 hours the counter didn't move (980,511), where APM 128 would have added ~5,500;
- after the next reboot, APM is still `254`.

↩️ **Undo:**
```bash
sudo systemctl disable --now disk-apm.service
sudo rm /etc/systemd/system/disk-apm.service
sudo smartctl -s apm,128 /dev/disk/by-id/ata-YOUR_DISK
```

> ⚠️ Not every disk honours APM. That's why you measure before and after: if the number doesn't drop, undo it.

---

## Step 5 (optional) · Test the whole disk

`PASSED` is not enough. The **long self-test** reads the disk's entire surface; it runs inside the disk itself and the server keeps working:

```bash
sudo smartctl -t long /dev/sda           # tells you how long it will take (here, ~95 min)
sudo smartctl -l selftest /dev/sda       # when done: should say "Completed without error"
```

✅ **Check:** `Completed without error` and, in `smartctl -A`, attributes **5, 197 and 198 at 0**.
↩️ **Undo:** nothing to undo: it only reads.

<details>
<summary>🩹 Real case: the long test always stopped at 10%</summary>

On this laptop, the first two long tests ended in `read failure` with **90% remaining**, always at the **same sector**: the one SMART flagged as pending. In other words, **90% of the disk had never been tested**.

A pending sector is fixed by **writing** to it: the disk tries it again and, if it really is bad, swaps it for a spare. But writing blindly to a disk with data on it is dangerous: if that sector belongs to a file, you destroy it. So first we found out, **read-only**, whether anything used it:

1. Convert the disk's sector number into a filesystem block number (where the partition starts and the block size, from `fdisk -l` and `tune2fs -l`).
2. `debugfs -R "icheck BLOCK"` → `<block not found>`: **no file** uses it.
3. `debugfs -R "testb BLOCK"` → `not in use`: not part of the filesystem's own structures either.

Only then was **that single sector** rewritten, with a command that would only write if three safeguards held **at that very moment**: the math gives the expected block, the sector **still can't be read**, and the block **is still free**.

Result: pending **0**, reallocated **0**, and the first **complete, error-free** long test in this disk's life.

> ⚠️ There's deliberately no command to copy here: a raw write to the wrong disk or the wrong sector destroys data. If it happens to you, read smartmontools' [bad block HOWTO](https://www.smartmontools.org/wiki/BadBlockHowto) and do your own math twice.
</details>

---

## 📊 A month later

The same laptop on December 9, this time with the real script:

```text
old-laptop.sh --check (read-only: nothing is changed)

Machine
  • Model: Presario CQ42 Notebook PC
  • CPU: Celeron(R) Dual-Core CPU       T3500  @ 2.10GHz
  🟡 CPU level: x86-64-v1 only. Check every program/image before installing it (many need v2).
  ✅ RAM: 1905 MiB

Power
  🟡 No battery. Unplugging = instant power cut: always 'sudo poweroff' first.

Lid
  ✅ Closing the lid does nothing (HandleLidSwitch=ignore).

Disks
  • /dev/sda: spinning disk (HDD)
  •     PASSED
  •     Power-on hours: 9227
  ✅     Bad sectors: none (reallocated, pending and offline-uncorrectable are 0)
  •     Head load cycles: 980511 (measure the rate: see the guide, step 4)
  •     APM: 254 (maximum performance)
```

| Before (Oct 31) | Now (Dec 9) |
|---|---|
| 🔴 Dead battery | 🟡 No battery (the warning stays so you don't forget) |
| 🟡 The lid put it to sleep | ✅ The lid does nothing |
| 🔴 1 pending sector | ✅ 0 (step 5) |
| APM 128 | APM 254 (step 4) |
| 980,511 cycles on Nov 8 | **980,511**: the same number, **666 hours later**. With the old APM it would have been ~230,000 more |

---

## ✅ By the end of this chapter

- [ ] You know how old your CPU is and which programs won't run on it.
- [ ] The dead battery is out, and you run `sudo poweroff` before unplugging.
- [ ] The server works with the lid closed (or propped).
- [ ] The disk head no longer parks every few seconds, and that survives a reboot.
- [ ] The disk passed the long test, or you know it must **not** hold the only copy of anything.

## 🧠 What I learned

- **"PASSED" is the disk's opinion of itself.** The numbers (5, 197, 198, 193) and a long test tell you more.
- **Measure before you change:** 60 seconds of measuring revealed 3 million cycles a year of wear nobody had noticed.
- **Old hardware changes jobs, it doesn't retire:** this disk no longer holds anything unique. It receives copies that also live in two other places (chapter 8).

**Next →** Chapter 2 · Closing the doors: key-only SSH, firewall and security updates *(English coming soon; [Spanish version](../es/02-cerrar-las-puertas.md))*.
