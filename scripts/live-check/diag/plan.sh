# Run 4: the same with no Kite code, and with a receiver that lives 2 s longer. Both apps carry the watcher.
ROUNDS=9; MINUTES=70
prepare() {
  make generate && make build > /dev/null || { tail -n 60 build/logs/build.log; return 1; }
  mkdir -p "$W/apps/debug" "$W/apps/plain/Kite.app/Contents/MacOS"; ditto "$(find "$HOME/Library/Developer/Kite-DerivedData" -path '*Debug/Kite.app' -maxdepth 6 | head -1)" "$W/apps/debug/Kite.app"
  swiftc -swift-version 5 -parse-as-library -target arm64-apple-macos14.0 -o "$W/apps/plain/Kite.app/Contents/MacOS/Kite" "$HERE/plain.swift" || return 1
  local i="$W/apps/plain/Kite.app/Contents/Info.plist"; plutil -create xml1 "$i"
  plutil -insert CFBundleExecutable -string Kite "$i"; plutil -insert CFBundleIdentifier -string com.example.plainlist "$i"
  plutil -insert CFBundlePackageType -string APPL "$i"; plutil -insert CFBundleShortVersionString -string 1 "$i"
  plutil -create xml1 "$W/e.plist"; plutil -insert 'com\.apple\.security\.get-task-allow' -bool YES "$W/e.plist"
  for a in plain debug; do codesign -f --deep -s - --entitlements "$W/e.plist" "$W/apps/$a/Kite.app" || return 1; done
}
VARIANTS=("kite-killed|debug|ax,walk,rkill,warp|watch" "kite-late|debug|ax,walk,rkill,rlate,warp|watch" "plain-killed|plain|ax,walk,rkill,warp|watch" "plain-late|plain|ax,walk,rkill,rlate,warp|watch")
