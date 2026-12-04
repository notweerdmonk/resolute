#!/usr/bin/env bats

setup() {
  PROJECT_ROOT="$(cd "${BATS_TEST_DIRNAME}/../.." && pwd)"
  # The helper is sourced through process substitution, so BASH_SOURCE inside
  # it is /dev/fd/63. Export the root first so its environment branch wins.
  export RESOLUTE_ROOT="$PROJECT_ROOT"
  source <(sed -E '/^continue-rebase-and-resolve( |$)/d' "$PROJECT_ROOT/scripts/resolute.bash")
  mkdir -p "$BATS_TMPDIR/bin"
  cat > "$BATS_TMPDIR/bin/vim" <<'VIM'
#!/usr/bin/env bash
echo "$@" > "$BATS_TMPDIR/vim_calls"
exit 0
VIM
  chmod +x "$BATS_TMPDIR/bin/vim"
  export PATH="$BATS_TMPDIR/bin:$PATH"
}

@test "check-conflicts returns 255 when no file is given" {
  run check-conflicts
  [ "$status" -eq 255 ]
}

@test "check-conflicts returns 0 for a clean file" {
  echo "clean content" > "$BATS_TMPDIR/clean.txt"
  run check-conflicts "$BATS_TMPDIR/clean.txt"
  [ "$status" -eq 0 ]
}

@test "check-conflicts returns 1 when conflict markers are present" {
  printf '<<<<<<< LEFT\na\n=======\nb\n>>>>>>> RIGHT\n' > "$BATS_TMPDIR/conflicted.txt"
  run check-conflicts "$BATS_TMPDIR/conflicted.txt"
  [ "$status" -eq 1 ]
}

@test "check-conflicts -a auto-adds a clean file and returns 0" {
  echo "clean content" > "$BATS_TMPDIR/clean2.txt"
  run check-conflicts -a "$BATS_TMPDIR/clean2.txt"
  [ "$status" -eq 0 ]
}

@test "git-resolve-vim rejects an unknown option" {
  run git-resolve-vim --unknown-mode
  [ "$status" -eq 2 ]
}

@test "git-resolve-vim passes a valid mode to the vim helper" {
  run git-resolve-vim left "$BATS_TMPDIR/clean.txt"
  [ "$status" -eq 0 ]
  [ -f "$BATS_TMPDIR/vim_calls" ]
  grep -q "ResolveAllConflicts('left')" "$BATS_TMPDIR/vim_calls"
}

@test "git-resolve-vim passes a base mode to the vim helper" {
  run git-resolve-vim base "$BATS_TMPDIR/clean.txt"
  [ "$status" -eq 0 ]
  [ -f "$BATS_TMPDIR/vim_calls" ]
  grep -q "ResolveAllConflicts('base')" "$BATS_TMPDIR/vim_calls"
}
