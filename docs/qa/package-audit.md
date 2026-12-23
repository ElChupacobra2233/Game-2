# Private desktop archive check

Run this optional check after both operating system archives and the checksum file for one edition have finished writing. Use the repository that contains the build commit and the same host Godot 4.7.2 editor used for export. The two commands below assume Python 3.12 on Linux and the default package folder. `a123f867` was the candidate of Operation First Impression. The present pair has its own section at the end.

```sh
python3 tools/qa/package_audit.py --ref a123f867 --edition demo
python3 tools/qa/package_audit.py --ref a123f867 --edition extended
```

Supply the exact build commit for `--ref`. Use `--out` for a different package directory, `--engine` for a specific host editor and `--timeout` to adjust the 1,800 second limit per engine process. The script prints SHA-256 values, PCK sizes and the two Godot summaries for each platform. A failed check exits nonzero. Run `python3 tools/qa/test_package_audit.py` for the small fixture tests without an engine or archives.

The check compares the Linux and Windows pair to the local checksum list. It checks ZIP paths, member types, CRCs, executable architecture, Linux execute permission, the PCK header and the exact guide and license texts. It recreates the engine notice from the selected commit in a temporary project. The host editor opens each PCK headlessly with disposable settings and saves. It checks the edition, excluded test resources, scripts, document data and timed captions, including the two Gravel recordings in Extended.

Use trusted local builds only. The host editor runs code from the Git revision and game pack. A checksum beside the ZIP cannot establish who built it. Neither packaged executable runs during this check. Test actual launches and input separately. Extract each ZIP to its own empty directory because both editions name their data file `HighWaterHotline.pck`.

## The pair of `f269165`

The packager takes the commit from Git into a clean folder, runs every stage there and exports only if all of them pass. The two package runs of this work at `9f7915d` were stopped before the export and left no archive.

Prepare the machine once with `tools/qa/machine.sh`. Then build and audit one edition after the other:

```sh
REF=f269165
export HWH_QA_JOBS=4 HWH_QA_TIMEOUT=14400
python3 tools/package.py --edition demo --ref "$REF"
python3 tools/qa/package_audit.py --edition demo --ref "$REF"
python3 tools/package.py --edition extended --ref "$REF"
python3 tools/qa/package_audit.py --edition extended --ref "$REF"
```

`HWH_QA_JOBS` is the number of stages at a time, `HWH_QA_TIMEOUT` the limit of one stage in seconds. Both archives of an edition and their checksum file are written to `build/packages`. In the names below `…` stands for the first eight characters of the commit.

| Archive | Files | Pack, bytes | SHA-256 |
| --- | ---: | ---: | --- |
| `HighWaterHotline-Demo-…-Linux-x64.zip` | 9 | 571,587,928 | `74a4e295eef89c19ccf34925e1e1eae321999db3a963b4388a5a77adb59708ef` |
| `HighWaterHotline-Demo-…-Windows-x64.zip` | 9 | 571,587,928 | `904ac927ffc56cb98e22663736721e636d91c44f7cfdbf6d1e7677e9302b83a8` |
| `HighWaterHotline-Extended-…-Linux-x64.zip` | 9 | 598,239,000 | `3962d6d68744d5fd1f7a6b2d0259bcc8cd80f07e834170496c7e97ebdeb6d34f` |
| `HighWaterHotline-Extended-…-Windows-x64.zip` | 9 | 598,239,000 | `a0d1df04eb59d3d67a2b0805047f0f627f979898d33148cd29a7429b3c4b43d5` |

| Check | Standalone | Extended |
| --- | --- | --- |
| Stages passed in the clean folder | 183 of 183 | 231 of 231 |
| Audit of both archives | Passed. 0 failures, 178 captions checked | Passed. 0 failures, 693 captions checked |
| Linux program, played by script | 21 of 21 pictures, closed by itself, exit code 0 | 22 of 22 pictures, closed by itself, exit code 0 |
| Windows program under Wine, played by script | 21 of 21 pictures, closed by itself, exit code 0 | 22 of 22 pictures, closed by itself, exit code 0 |

The stage table at `f269165` has 183 stages for Standalone and 231 for Extended.

All four programs were started from exactly these archives, each with an empty profile, on llvmpipe at 1280 × 720. The Windows ones ran under Wine 9.0. Every picture of the four runs was looked at. The logs hold no error, only one warning each about the display (V-Sync, or the white level under Wine). Under Wine key 4 of the beige phone keeps its amber frame, because the pointer rests on it.

Three more machines took the same commit from Git. One built Extended and played both programs from its own archives with the same result: 231 of 231 stages, audit passed, 22 of 22 pictures and exit code 0 each time. One did the same with Standalone: 183 of 183 stages, audit passed, 21 of 21 pictures and exit code 0 each time, there under Wine 10. The third ran the stages of both editions without a failure. The hashes of two builds of one commit differ, because Godot does not write some of the 42 scenes the same way twice. At `d69c36b` the other 2,916 files of the Extended pack were compared and were identical.

### Start what was packed

The audit does not start either program. Give every archive an empty folder, an empty profile and a display of its own:

```sh
unzip -d /absolute/linux build/packages/HighWaterHotline-Extended-*-Linux-x64.zip
Xvfb :77 -screen 0 1600x900x24 &
cd /absolute/linux/HighWaterHotline
DISPLAY=:77 XDG_DATA_HOME=$(mktemp -d) XDG_CONFIG_HOME=$(mktemp -d) XDG_CACHE_HOME=$(mktemp -d) \
  ./HighWaterHotline.x86_64 --audio-driver Dummy --resolution 1280x720 &
cd /absolute/repository
HWH_NATIVE_BOOT_TIMEOUT=900 HWH_NATIVE_FRAME_TIMEOUT=900 \
  python3 tools/qa/native.py /absolute/output :77 --extended --handset --mouse-restore
```

Leave out `--extended` for Standalone. The Windows program needs the Wine command in [the performance notes](performance.md) and an empty `WINEPREFIX`. The script goes through title, log, save, walk, restore, terminal, a dialled number and quit. It ends with "Clean close request processed". It finds things by their colour in fixed places, so a repaint of the desk can stop it without a fault in the game. Look at its last picture before you search in the game.
