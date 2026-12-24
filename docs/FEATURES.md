# What is added, in detail

The changes in the common code of LineageOS are off by default and are turned on for this phone in
its overlay (`device/xiaomi/sm6250-common/overlay/SM6250Frameworks/res/values/config.xml`). The
names of the switches are given below; to leave a feature out, remove its line there (see
[MAINTAINING.md](MAINTAINING.md)).

## Duress password (from GrapheneOS)

A second PIN and a second password that you choose yourself. If one of them is entered where the
phone asks for the real one, the encryption keys are erased and the phone turns off. Nobody can
restore the data after that.

Switch: `config_duressPasswordSupported`.

## Second factor PIN (from GrapheneOS)

After the fingerprint the lock screen asks for a short PIN: the fingerprint alone no longer opens
the phone. So the main password can be long; it is asked as usual after a restart and from time to
time. The menu entry is visible when a fingerprint is enrolled and unlocking with it is on.

## USB-C port control (from GrapheneOS)

Replaces "Restrict USB" of LineageOS. Modes: off, charging-only, charging-only when locked, the same
but not before the first unlock after a start, on. In the "when locked" modes a connection that
existed before locking keeps working, new ones only charge.

The states of the port are implemented in the kernel (dwc3-msm).

Switch: `config_usbPortSecuritySupported`.

## Slower guessing of the lock screen PIN

The PIN goes through scrypt with 32 MB of memory (N=2^15, r=8, p=1) before it is checked, an
estimated 0.2 to 0.3 s per attempt. Unchanged Android uses 0.5 MB (N=2^9). Guessing becomes about 64
times more expensive for an attacker who has got around the limit on attempts in the security chip.
The setting is stored with the PIN, so set the PIN, the second factor PIN and the duress password
again if you change it.

Switch: `config_strongCredentialScrypt`.

## Charging

**Bypass.** At the charge limit the phone runs from the charger and the battery rests.

**Speed.** 5 V / 1.5 A, 5 V / 2 A or fast. Slow charging keeps the battery cooler. The change works
at once, without replugging the cable.

## CPU and GPU frequency limits

The highest frequency of each group of CPU cores and of the GPU, optionally applied again after a
restart, never in safe mode.

## Hotspot

On the page of the Wi-Fi hotspot: hidden network, channel and the time after which it turns off by
itself. "Connected devices" shows who is connected, can block a device or allow only known ones, and
can tell you when a new one connects.

Switch: `config_wifiTetherExtraSettings`.

## Flashlight brightness

Up to 200 mA, adjustable while the light is on.

## MIUI / HyperOS camera

The Leica v5.0 Beta 7.3 port. It usually runs with the rights of the system. Here it does not: it
has its own signing key and only the permissions a camera needs, no network access until you allow
it, and its attempts to change protected settings are ignored.

Switches: `config_networkAccessRestrictedByDefault`, `config_settingsWritesIgnoredPackages`.

## Fixes

- **Camera access** in Quick Settings really blocks the camera. The driver claimed that it can blank
  the picture, but did not do it; now the app does not get the camera at all.
- **Chromium browsers** (Brave and others) start. A new part of Android 17 stopped with an error on
  the old 4.14 kernel of this phone.
- **GCam 9** works. The graphics driver comes from another phone and its OpenCL crashes GCam. OpenCL is
  hidden from apps, so GCam uses OpenGL. The MIUI camera still has OpenCL.
- **Night and astro photos.** The kernel no longer reports a camera failure on exposures longer than
  5 seconds. Known limit: if you cancel an astro photo in the middle, the camera has to be opened
  again; the reason is in the closed driver.
- **NFC** no longer stops after standby.
- The RedCherry kernel is built from source, not taken as a finished file.
