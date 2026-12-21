# Private desktop archive check

Run this optional check after both operating system archives and the checksum file for one edition have finished writing. Use the repository that contains the build commit and the same host Godot 4.7.2 editor used for export. The two commands below assume Python 3.12 on Linux and the default package folder.

```sh
python3 tools/qa/package_audit.py --ref a123f867 --edition demo
python3 tools/qa/package_audit.py --ref a123f867 --edition extended
```

Supply the exact build commit for `--ref`. Use `--out` for a different package directory, `--engine` for a specific host editor and `--timeout` to adjust the 1,800 second limit per engine process. The script prints SHA-256 values, PCK sizes and the two Godot summaries for each platform. A failed check exits nonzero. Run `python3 tools/qa/test_package_audit.py` for the small fixture tests without an engine or archives.

The check compares the Linux and Windows pair to the local checksum list. It checks ZIP paths, member types, CRCs, executable architecture, Linux execute permission, the PCK header and the exact guide and license texts. It recreates the engine notice from the selected commit in a temporary project. The host editor opens each PCK headlessly with disposable settings and saves. It checks the edition, excluded test resources, scripts, document data and timed captions, including the two Gravel recordings in Extended.

Use trusted local builds only. The host editor runs code from the Git revision and game pack. A checksum beside the ZIP cannot establish who built it. Neither packaged executable runs during this check. Test actual launches and input separately. Extract each ZIP to its own empty directory because both editions name their data file `HighWaterHotline.pck`.
