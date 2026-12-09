<div align="center">

# 🏠 homelab · old hardware, serious security

**A 2010 laptop with no battery and a PC that sat unused for 2 years, turned into a genuinely secure server, without buying anything.**
A step-by-step guide: every chapter has the why, the commands, how to check it worked and how to undo it.

🌐 [Español](README.md) · **English**

[![check](https://github.com/Ekzzzzzz/homelab/actions/workflows/check.yml/badge.svg)](https://github.com/Ekzzzzzz/homelab/actions/workflows/check.yml)
![Debian](https://img.shields.io/badge/Debian-13-A81D33?logo=debian&logoColor=white)
![Proxmox VE](https://img.shields.io/badge/Proxmox_VE-9-E57000?logo=proxmox&logoColor=white)
![Tailscale](https://img.shields.io/badge/Tailscale-tag_ACLs-242424?logo=tailscale&logoColor=white)
![Scripts: MIT](https://img.shields.io/badge/scripts-MIT-blue)
![Text: CC BY 4.0](https://img.shields.io/badge/text-CC_BY_4.0-lightgrey)

</div>

<!-- 📷 TODO: photo of both machines (img/cover.jpg), nothing personal in the background -->

## 🤔 Who is this for?

Anyone with **an old laptop in a drawer** or **a PC they no longer use** who wants a home server that is **actually secure**: no ports open to the internet, encrypted backups, and alerts on your phone when something breaks.

**Old hardware isn't worn-out hardware:** this laptop's disk was 16 years old but had been switched on for only 350 days. Here you learn to measure that and give it a job it can handle.

You don't need to know much: I started with basic bash. Every chapter explains the **why**, with an analogy, before each command.

## 🖥️ The hardware

| | Old laptop | Idle PC |
|---|---|---|
| **Machine** | HP Compaq Presario CQ42 (2010) | Gaming PC unused for 2 years |
| **CPU / RAM** | Celeron T3500, 2 cores · 2 GB | Core i5-12400F, 6 cores · 16 GB |
| **Disk** | 320 GB HDD with **980,000** head load cycles | 1 TB NVMe SSD |
| **Quirk** | **No battery** (it was dead), lid closed | No monitor or keyboard: managed over the network |
| **Its job** | Ad-blocking DNS, receiving backups, watching | Proxmox: isolated virtual machines |

## 🗺️ How it fits together

```mermaid
flowchart LR
  subgraph Internet
    HOOK[Webhook callers]
    HC[healthchecks.io]
    NTFY[Phone alerts]
  end
  subgraph Tailnet[Tailscale private network · tag-based ACLs]
    subgraph PVE[Idle PC → Proxmox VE]
      PROD[Production VM<br/>n8n + PostgreSQL]
      LAB[Lab VM<br/>test data]
    end
    OLD[Old laptop<br/>Debian · DNS · backups]
    WS[My laptop<br/>Fedora]
  end
  HOOK -- "/webhook only" --> PROD
  OLD -- "pulls the encrypted backup · read-only" --> PROD
  OLD -- "copy" --> WS
  PROD & OLD & WS -- "heartbeat every 5 min" --> HC
  PVE & OLD -- "disk · backups · space" --> NTFY
```

## 📚 Chapters

| # | Chapter | 🇬🇧 | 🇪🇸 |
|---|---|---|---|
| 1 | [The old laptop: is it still good for anything?](docs/en/01-old-laptop.md) — disk health, no battery, lid closed | ✅ | ✅ |
| 2 | Closing the doors: key-only SSH, firewall and security updates | 🔜 | [✅](docs/es/02-cerrar-las-puertas.md) |
| 3 | The home's DNS with ad blocking (AdGuard Home) | 🔜 | 🔜 |
| 4 | Tailscale: your private network, no open ports | 🔜 | 🔜 |
| 5 | The idle PC → hardened Proxmox (2FA, keys only, firewall) | 🔜 | 🔜 |
| 6 | Isolated virtual machines, and the proof they can't see each other | 🔜 | 🔜 |
| 7 | Docker without ports opening behind your back | 🔜 | 🔜 |
| 8 | n8n + PostgreSQL, exposing **only** the webhook | 🔜 | 🔜 |
| 9 | Encrypted backups in 3 places, with a tested restore | 🔜 | 🔜 |
| 10 | Phone alerts and a dead man's switch | 🔜 | 🔜 |
| 11 | The version rule: nothing fresh off the press | 🔜 | 🔜 |

Every chapter follows the same mould: **🤔 why** · **🧰 what you need** · the steps · **✅ check** · **↩️ undo** · **🧠 what I learned**.

## 🛡️ Safe to install

- **No `curl | bash`.** Clone the repo, read the script, then run it.
- **Scripts are read-only by default.** To change anything you ask for it with `--apply`: the script shows the file it will write, asks, keeps a `.bak` of the old one and tells you how to undo it.
- **Tested on every change:** [ShellCheck](https://www.shellcheck.net/) and tests that never touch the real `/etc`, on GitHub Actions (badge above).
- **No personal data:** before every `push`, a scanner looks for IPs, MACs, emails, phone numbers, tokens and keys. It must find 0.

## 🚧 What's still missing

This is a real homelab, and these aren't done yet:

- [ ] **A UPS with NUT**: without a battery, a blackout still cuts the laptop's power.
- [ ] **Full-VM backups** (`vzdump`): today the application is backed up, not the machine.
- [ ] **Everything as code with Ansible**: today it's configured by hand, following this guide.

Each item that gets done becomes a chapter.

## 📄 License

Use it, copy it and change it, for work too. Just one thing: **say where it came from**.

- **Scripts:** [MIT](LICENSE), the most common open-source license. Use them anywhere as long as you keep the author notice. No warranty: read them before running them.
- **Text and images:** [CC BY 4.0](docs/LICENSE). Share and adapt them (translate them, use them in a class) with credit.

---

<sub>Built by [@Ekzzzzzz](https://github.com/Ekzzzzzz). My full lab notebook is private because it holds real addresses; this is the reviewed, sanitized version.</sub>
