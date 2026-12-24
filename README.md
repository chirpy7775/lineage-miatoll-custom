# LineageOS 24 for the Redmi Note 9 Pro family (miatoll)

Build your own [LineageOS](https://lineageos.org) 24 (Android 17) for the Redmi Note 9 Pro, 9S, 9
Pro Max, Note 10 Lite and POCO M2 Pro (miatoll), with security features from GrapheneOS and fixes
for this phone. One command, `./los`, downloads the sources, applies the patches from this
repository, builds, signs with your own keys, and later updates everything to the newest LineageOS.

It is a personal project, **not affiliated with LineageOS, crDroid, GrapheneOS or Xiaomi**. Only our
changes are here, as patches; everything that is not listed below is LineageOS with the device trees
of crDroid and the RedCherry kernel.

## What is added

| Addition | Where to find it on the phone |
|---|---|
| **Duress password**: a second password that erases the phone | Settings > Security & privacy > Device unlock |
| **Second factor PIN** after the fingerprint | Settings > Security & privacy > Device unlock > Fingerprint |
| **USB-C port control**: charging-only, off, only when locked | Settings > Security & privacy > More security & privacy |
| **Slower guessing** of the lock screen PIN (stronger scrypt) | works by itself |
| **Charging bypass**: at the charge limit the phone runs from the charger | Settings > Battery > Charging control |
| **Charging speed**: 5 V / 1.5 A, 5 V / 2 A or fast | Settings > Battery |
| **CPU and GPU frequency limits** | Settings > Battery > Frequency limits |
| **Hotspot**: hidden network, channel, list of connected devices, blocking | Settings > Network & internet > Hotspot & tethering > Wi-Fi hotspot |
| **Flashlight brightness** | hold the flashlight tile in Quick Settings |
| **MIUI / HyperOS camera** (Leica), isolated from the rest of the system | app list |
| **Fixes**: GCam 9, night photos, Brave and other Chromium browsers, NFC, the camera switch in Quick Settings | work by themselves |

How each one works and its limits: [docs/FEATURES.md](docs/FEATURES.md).

## What you need

- A PC with 64-bit Linux: Ubuntu 24.04 or Linux Mint 22 are the easiest.
- 32 GB of RAM or more.
- About 400 GB of free space, preferably on an SSD.
- An internet connection without a traffic limit: the first download is over 100 GB.
- The phone with an unlocked bootloader ([docs/INSTALL.md](docs/INSTALL.md)).

The first build takes a few hours, mostly without you.

## Quick start

```bash
git clone <address of this repository> lineage-miatoll-custom
cd lineage-miatoll-custom

./los setup      # checks the computer and installs what is missing
./los sync       # downloads LineageOS and applies the patches
./los keys       # creates your signing keys, once
./los build      # builds and signs
```

Then put it on the phone: [docs/INSTALL.md](docs/INSTALL.md). The first installation erases the
phone.

> **Copy the keys to a safe place.** `./los keys` prints where they are. Without them you cannot
> update the phone again without erasing it.

## Updating

LineageOS gets the Android security patches once a month and smaller changes every day. Your build
does not update by itself:

```bash
./los update
```

downloads what is new, applies the patches, builds, and prints the command that installs the result
over USB. Nothing is erased. `./los update --check` only shows whether there is something new.

## Read more

| Document | About |
|---|---|
| [docs/BUILDING.md](docs/BUILDING.md) | the same steps in detail, settings, problems and solutions |
| [docs/INSTALL.md](docs/INSTALL.md) | first installation, updating, going back |
| [docs/FEATURES.md](docs/FEATURES.md) | every addition explained |
| [docs/MAINTAINING.md](docs/MAINTAINING.md) | how the project works, your own changes, when a patch no longer fits |

## Before you decide

- The bootloader stays unlocked: whoever has the phone in their hands can write other software to it.
  Your data stays encrypted with your PIN or password.
- You are responsible for updates. If you stop building, the phone stops getting security fixes.
- Apps that accept only the stock system (some banks, payments) may refuse to run.
- Do not report problems of this build to LineageOS, crDroid or the authors of the kernel.

## Credits and licenses

- LineageOS: the system; crDroid: device trees for miatoll.
- swiitchOFF: RedCherry kernel and camera tree; PLugo-AI: port of the MIUI camera.
- [GrapheneOS](https://grapheneos.org): duress password, second factor PIN, USB-C port control.
- Authorship of ported commits is kept in the patches. Kernel patches are GPL-2.0, like the kernel;
  everything else is Apache-2.0, like the code it patches.
