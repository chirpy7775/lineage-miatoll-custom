# Putting the build on the phone

`./los build` leaves the finished files in `~/lineage-miatoll/builds/miatoll-<date>/`: the ROM zip,
`recovery.img` for the first installation and `SHA256SUMS`.

One build fits all phones of the family: Redmi Note 9S, Note 9 Pro, Note 9 Pro Max, Note 10 Lite and
POCO M2 Pro.

You need a USB cable that carries data, and `adb` and `fastboot` (`./los setup` installs them).

## First installation

**This erases everything on the phone**, also if another custom ROM runs on it. Copy your data to
another place first.

The steps are the ones of the official [LineageOS
guide](https://wiki.lineageos.org/devices/miatoll/install) with your files. We have not done them on
a phone with the Xiaomi system ourselves, so read the official guide too.

1. **Unlock the bootloader**, if it is not unlocked yet, with Xiaomi's program Mi Unlock (Windows). It
   erases the phone, and Xiaomi may let you wait for days. The official guide describes it. A phone with
   any custom ROM is unlocked already.

2. **Firmware.** The phone needs the firmware of the last Xiaomi system based on Android 12 (MIUI 14).
   If the phone still runs the Xiaomi system, install all its updates before unlocking.

3. **Start the bootloader.** Turn the phone off, hold Volume down + Power until "FASTBOOT" appears.
   Connect USB, then:

   ```bash
   cd ~/lineage-miatoll/builds/miatoll-<date>
   sha256sum -c SHA256SUMS                 # every line must say OK
   fastboot flash recovery recovery.img
   ```

   Do not flash anything else, and do **not** lock the bootloader: the phone would not start.

4. **Start the recovery** at once: hold Volume up + Power until the LineageOS logo appears. If the phone
   starts the old system instead, it may put its own recovery back: repeat step 3.

5. **Erase.** **Factory reset**, **Format data / factory reset**, confirm, go back.

6. **Install.** **Apply update**, **Apply from ADB**, then on the computer:

   ```bash
   adb -d sideload lineage-24.0-*-miatoll.zip
   ```

   The percentage may stop at 47 %, that is normal. "Signature verification failed" must **not** appear;
   if it does, the recovery of step 3 is not the one from your build.

7. Go back and choose **Reboot system now**. The first start takes up to 15 minutes.

**Google apps** are not included. If you want them, they must be installed before the first start:
after step 6 sideload the package that the [LineageOS wiki](https://wiki.lineageos.org/gapps) names
for this Android version. We have not tried it with this build.

## Updating

Keeps all data. Keep the phone above 50 % battery.

1. On the phone, turn on USB debugging in Developer options, connect USB, then:

   ```bash
   adb reboot recovery
   ```

   Without USB debugging: turn the phone off, then hold Volume up + Power until the LineageOS logo appears.

2. In the recovery: **Apply update**, then **Apply from ADB**. On the computer, the command that
   `./los build` printed:

   ```bash
   adb sideload <directory of the build>/lineage-24.0-<date>-UNOFFICIAL-miatoll.zip
   ```

   The percentage on the computer may stop at 47 % and the command may end with "Total xfer: 1.00x".
   Both are normal. The phone says when it is done.

3. **Reboot system now.**

| Message | Meaning |
|---|---|
| `no devices/emulators found` | "Apply from ADB" is not selected on the phone, or the cable or the USB port does not work: try another one |
| `unauthorized` | the phone is still in Android and waits for you to allow USB debugging |
| "Signature verification failed" | the build is signed with other keys than the recovery on the phone. Choose **No**: an update signed with other keys does not start with the old data |
| a question or an error about a "downgrade" | the build is older than the one on the phone; one with an older security patch level is refused |

This phone has only one copy of the system. If a new build does not start, hold Volume up + Power to
open the recovery and sideload the previous zip; keep it until the new one has proved itself. The
recovery accepts it only if its security patch level (the month) is not older than the installed
one.

## Going back

- **To another custom ROM:** its own guide from the beginning. Erases the phone.
- **To the Xiaomi system:** the fastboot ROM for your exact model with Xiaomi's flash program. Erases the
  phone. Never lock the bootloader with a ROM made for another model or region.
