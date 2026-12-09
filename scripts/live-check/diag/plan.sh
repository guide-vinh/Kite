# Run 3: which part of the harness does it take? Today's Debug build, one part at a time.
ROUNDS=8
prepare() {
  make generate && make build > /dev/null || { tail -n 60 build/logs/build.log; return 1; }
  mkdir -p "$W/apps/debug"; ditto "$(find "$HOME/Library/Developer/Kite-DerivedData" -path '*Debug/Kite.app' -maxdepth 6 | head -1)" "$W/apps/debug/Kite.app"
}
VARIANTS=("all|debug|ax,walk,rkill,warp|" "ax-only|debug|ax|" "ax-walk|debug|ax,walk|" "rkill-only|debug|rkill|" "warp-only|debug|warp|" "rkill-warp|debug|rkill,warp|")
