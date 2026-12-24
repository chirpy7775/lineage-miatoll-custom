# Changing the patches, keeping them working

## How it works

- `patches/<repository>/` holds our commits for one repository of the sources, `BASE.txt` names the
  repository and the commit they were made on.
- `local_manifest.xml` adds the repositories of the phone to LineageOS.
- `device.conf` holds everything else that is special about this phone. `los` and `scripts/` are the
  same for all phones.
- `./los sync` puts every patched repository on the LineageOS commit and applies the patches as
  commits on top. Repositories without news are left alone, so the next build is short.

## Changing something

```bash
cd ~/lineage-miatoll/tree/packages/apps/Settings
# edit, then:
git commit -a
cd <this repository>
./los build Settings                      # quick check: only this module
./los export packages/apps/Settings       # save the commits as patches
git diff                                  # look at the result, commit it
```

`./los export` without a name saves all repositories that have patches already. To change an existing
commit, use `git rebase -i` in the source repository. If a directory in `patches/` is deleted, the
repository goes back to the original with the next `./los sync` or `./los patch`.

`./los sync` and `./los build` stop if a patched repository has commits or edits that are not saved
here, so nothing gets lost.

## A patch does not fit a new LineageOS

`./los update` names the patch and changes nothing. To repair it:

```bash
./los sync --adapt       # goes on and stops at the conflict; it prints the directory
cd <that directory>
git status               # lists the files with conflicts
```

Open each of them. The places are marked:

```
<<<<<<< HEAD
the new LineageOS code
=======
our code
>>>>>>> Settings: ...
```

Keep the LineageOS code, put our change back into it, remove the three marker lines. Then:

```bash
git add <file>
git am --continue              # if the next patch also conflicts, repeat
cd <this repository>
./los export <repository>      # save the adapted patches
./los patch                    # go on with the other repositories
./los build
```

`git am --skip` leaves a patch out, for example because LineageOS now has the same change.

## After a good build

Test it on the phone, then:

```bash
./los export                   # the patches now sit on the new LineageOS
./los tested                   # tested/ gets the exact revisions of this build
git add -A && git commit
```

`tested/` is what `./los sync --tested` uses: a state that is known to build, whatever happens in
LineageOS later.

## Special about this phone

- There is no official LineageOS 24 for it. Device trees (crDroid), kernel (RedCherry) and the MIUI
  camera are pinned to exact commits in `local_manifest.xml` and are **not** updated by `./los update`.
  To move to a newer commit: change `revision` there and run `./los sync`.
- The proprietary files belong to one crDroid build. For another one change the `BLOBS_` lines in
  `device.conf`; `./los sync` then extracts them again. It also does that when the lists of files in
  the device trees change.
## Building on another computer

`tools/host-sync.sh` copies the project to a build computer and brings changed patches back.
