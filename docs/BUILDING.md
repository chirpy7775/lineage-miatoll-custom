# Building, step by step

You need no experience with Android builds. Each command says at the end what comes next, and every
command can be repeated: finished work is not done twice.

## What you need

- A PC with 64-bit Linux. Ubuntu 24.04 and Linux Mint 22 are tested.
- 32 GB of RAM. With 16 GB add 16 to 32 GB of swap and expect it to be slow.
- About 400 GB of free disk space, better on an SSD.
- A good internet connection for the first download (more than 100 GB).

If the home directory is too small, copy `los.conf.example` to `los.conf` and set `LOS_HOME` to a
directory on another disk (Linux file system, not NTFS).

## The first build

```bash
git clone <this repository>
cd <this repository>
./los setup      # installs missing packages (asks for your password)
./los sync       # downloads the sources and applies the patches: hours
./los keys       # creates your signing keys: a minute
./los build      # 1 to 6 hours the first time
```

The result is a directory in `~/lineage-miatoll/builds/` with the ROM zip, the images for the first
installation and `SHA256SUMS`. Go on with [INSTALL.md](INSTALL.md).

**Save the keys.** `./los keys` tells you where they are. The phone accepts updates only if they are
signed with the same keys. Without them an update means erasing the phone. Never publish them.

The proprietary files of the phone (camera, modem and so on) may not be distributed here.
`./los sync` downloads the official crDroid build for miatoll (1.7 GB) and takes them from it. If that
download does not work, get the zip named in `device.conf` yourself and run `./los blobs <zip>`.

## Updates

```bash
git pull         # new versions of the patches, if there are any
./los update     # newest LineageOS, patches, build
```

LineageOS changes every day; the monthly security patches usually arrive in the first days of a
month. `./los update --check` only shows what is new. If nothing has changed since the last build,
`./los update` does not build.

Before anything in your sources is changed, the patches are tried on the new version. If one does not
fit, `./los update` stops and the sources stay as they are.

## If something goes wrong

| What you see | What to do |
|---|---|
| The download stops or fails | Run the same command again. On a slow connection set `LOS_SYNC_JOBS=2` in `los.conf` |
| "a patch does not fit the new LineageOS" | Wait for an update of this project, or build our last working state: `./los sync --tested`, then `./los build` |
| The newest LineageOS does not build | The same: `./los sync --tested`, then `./los build` |
| The build stops without a clear error, "Killed" | Not enough memory: close programs, add swap, run `./los build` again; it goes on where it stopped |
| "No space left on device" | Delete old directories in `builds/`, or `out/` in the source tree (the next build then starts from zero) |
| "the sources have commits or edits" | You changed something in the sources: see [MAINTAINING.md](MAINTAINING.md) |

The logs are in `~/lineage-miatoll/logs/`. The reason of a failed build is near the first `error:` or
`FAILED:`.
