# Run 2: who disposes of the drag, and does the crash go away when that waits? The shipped 0.1.14 and today's Debug build, signed ad hoc.
ROUNDS=9
shipped() { mkdir -p "$W/apps/$1" && curl -fsSL -o "$W/$1.zip" "https://github.com/guide-vinh/Kite/releases/download/v$2/$3" && ditto -xk "$W/$1.zip" "$W/apps/$1"; }
prepare() {
  shipped s0114 0.1.14 Kite-0.1.14-macOS.zip || return 1
  make generate && make build > /dev/null || { tail -n 60 build/logs/build.log; return 1; }
  mkdir -p "$W/apps/debug"; ditto "$(find "$HOME/Library/Developer/Kite-DerivedData" -path '*Debug/Kite.app' -maxdepth 6 | head -1)" "$W/apps/debug/Kite.app"
  plutil -create xml1 "$W/e.plist"; plutil -insert 'com\.apple\.security\.get-task-allow' -bool YES "$W/e.plist"
  for a in s0114 debug; do codesign -f --deep -s - --entitlements "$W/e.plist" "$W/apps/$a/Kite.app" || return 1; done
  printf '#import <AppKit/AppKit.h>\nint main(){ return NSApp != nil; }\n' > "$W/a.m"; clang -g -framework AppKit "$W/a.m" -o "$W/a"
  lldb -b -o 'b main' -o run -o "command script import $HERE/dis.py" "$W/a" > "$OUT/hiservices.txt" 2>&1
  return 0
}
H=ax,walk,rkill,warp
VARIANTS=("s0114-watch|s0114|$H|watch" "s0114-defer|s0114|$H|watch-defer" "debug-watch|debug|$H|watch" "debug-defer|debug|$H|watch-defer" "debug-watch-person|debug||watch")
