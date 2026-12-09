# Run 1: is it old, and does it need the harness? The shipped 0.1.7 and 0.1.14, and today's Debug build.
shipped() { mkdir -p "$W/apps/$1" && curl -fsSL -o "$W/$1.zip" "https://github.com/guide-vinh/Kite/releases/download/v$2/$3" && ditto -xk "$W/$1.zip" "$W/apps/$1"; }
prepare() {
  shipped s0107 0.1.7 Kite-0.1.7.zip && shipped s0114 0.1.14 Kite-0.1.14-macOS.zip || return 1
  make generate && make build > /dev/null || { tail -n 60 build/logs/build.log; return 1; }
  mkdir -p "$W/apps/debug"; ditto "$(find "$HOME/Library/Developer/Kite-DerivedData" -path '*Debug/Kite.app' -maxdepth 6 | head -1)" "$W/apps/debug/Kite.app"
}
H=ax,walk,rkill,warp
VARIANTS=("s0107-harness|s0107|$H|" "s0107-person|s0107||" "s0114-harness|s0114|$H|" "s0114-person|s0114||" "debug-harness|debug|$H|" "debug-person|debug||")
