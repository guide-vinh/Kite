# Release zips carry no AppleDouble entries, are checked after zipping, are renamed, and a DMG ships beside them
- **Date:** 2026-12-03
- **Author:** Supervisor (PO full authority 2026-11-24), brief DISTZIP; recorded by the DISTZIP Peer

- **Context:** Kite 0.1.7's zip was made with `ditto -c -k --keepParent` (`scripts/dist.sh`,
  `scripts/developer-id.sh`). ditto stored every extended attribute (`com.apple.provenance` on each file of the
  build) as an AppleDouble `._*` entry. Archive Utility merges those back into attributes, but plain `unzip` and
  other unzippers write them as files inside `Kite.app`, so the sealed resources no longer match and Gatekeeper says
  "Apple could not verify Kite is free of malware". The Supervisor re-zipped 0.1.7 by hand with
  `--norsrc --noextattr --noqtn` and built a DMG by hand. Separately, the asset `Kite-<x.y.z>.zip` has the same name
  as GitHub's automatic "Source code" archive of the tag, so users picked the wrong download.
- **Decision:**
  - Every zip of the app is made by one helper, `developer-id.sh zip` / `zip_app`:
    `ditto -c -k --norsrc --noextattr --noqtn --keepParent`. The staple ticket is a file
    (`Contents/CodeResources`), so it survives.
  - `developer-id.sh check-zip <zip> [--notarized]` runs after every zip in `make dist` and `make notarize` (dry runs
    too): no `._*` or `__MACOSX` entry (`zipinfo -1`); a plain `unzip` into a temporary folder gives one app that
    passes `codesign --verify --deep --strict`; with `--notarized` (real runs) also `stapler validate` and
    `spctl --assess --type execute`. A failure stops the run before anything is published.
  - The update zip is named `Kite-<x.y.z>-macOS.zip` (`zip_name` in `dist.sh`); the appcast enclosure URL is built
    from the same name. Installed copies are unaffected: Sparkle takes the URL from the appcast. The legacy
    (Kite-releases) bridge publish uses the same name.
  - A first-download disk image `Kite-<x.y.z>.dmg` (`developer-id.sh dmg`, `notarize-dmg`; `disk_image` in
    `dist.sh`), following the Supervisor's 0.1.7 recipe: a folder with a ditto copy of the stapled app and an
    `Applications -> /Applications` symlink (the drag target; a link inside the image, not a path the script reads,
    so it is the one fixed path here), `hdiutil create -volname "Kite <x.y.z>" -fs HFS+ -format UDZO`, signed with
    the same Developer ID identity as the app (`--timestamp`; `--timestamp=none` in dry runs), verified, then (real
    run) submitted with the same notarytool keychain profile, stapled, `stapler validate`,
    `spctl -a -t open --context context:primary-signature`, attached read-only (`-nobrowse`) and the app inside
    assessed with spctl. Published with the zip and appcast.xml in one `gh release create` (and in a republish's
    `gh release upload --clobber`); not sent to the legacy repo (its users update through the zip).
  - README: Download names the DMG and `Kite-x.y.z-macOS.zip` "(not the Source code archives)"; Install puts the DMG
    first, the zip second.
- **Alternatives considered:**
  - `ditto --sequesterRsrc`: puts the attributes under `__MACOSX/`, which plain unzip still extracts next to the app;
    rejected.
  - Stripping attributes with `xattr -cr` before zipping: changes the build in place and does not protect the
    `make notarize` submission zip; the ditto flags cover every zip in one place.
  - A separate, later DMG step or publishing the DMG by hand: the DMG is made and notarized before anything is
    published, so a failure leaves nothing half released; it only adds one notarization wait.
- **Consequences:**
  - A real `make dist` now waits for two notarizations (app zip, then DMG).
  - `hdiutil attach` prints a deprecation warning on macOS 27 (suggesting `diskutil image attach`); it still works,
    and `diskutil image` does not exist on macOS 14, so it stays.
  - A `--republish` of a version released under the old name uploads `Kite-<x.y.z>-macOS.zip` beside the old
    `Kite-<x.y.z>.zip` asset (the feed then points at the new one); delete the old asset by hand if wanted.
  - The 2026-12-02 ADR's enclosure URL `.../Kite-<x.y.z>.zip` is superseded by `.../Kite-<x.y.z>-macOS.zip`.
