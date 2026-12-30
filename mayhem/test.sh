#!/usr/bin/env bash
# RUNS the upstream parser CLI (built by build.sh with normal flags) on known TypeScript inputs and
# diffs the AST dump (node kinds + source positions) against golden files.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${SRC:=/mayhem}"
cd "$SRC"

emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

BIN="$SRC/build/tests/ts-new-parser"
if [ ! -x "$BIN" ]; then echo "missing $BIN: mayhem/build.sh did not build it" >&2; emit_ctrf ts-new-parser-golden 0 1 0; exit 1; fi

pass=0; fail=0
for src in "$SRC"/mayhem/tests/*.ts; do
  gold="${src%.ts}.golden"
  out="$("$BIN" --line "$src" 2>/dev/null)"
  if [ -n "$out" ] && [ "$out" == "$(cat "$gold")" ]; then pass=$((pass+1)); else echo "MISMATCH: $src" >&2; fail=$((fail+1)); fi
done
[ $((pass+fail)) -gt 0 ] || fail=1
emit_ctrf ts-new-parser-golden "$pass" "$fail" 0
