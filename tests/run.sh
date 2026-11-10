#!/usr/bin/env bash
# Lint and test endstate: bash -n, shellcheck (when installed) and the offline self-test under every
# distinct bash on this machine (on macOS that includes /bin/bash 3.2). `--live` adds `endstate --control`.
# Exit 0 only when every step ran and passed.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 2

MIN_CHECKS=46  # the self-test's check count today; fewer ok lines means checks went missing
status=0
failed() { echo "FAIL: $*"; status=1; }

echo "== bash -n"
for f in endstate tests/run.sh; do bash -n "$f" || failed "bash -n $f"; done

echo "== shellcheck"
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck endstate tests/run.sh || failed "shellcheck"
else
  echo "SKIP: shellcheck is not installed, so the lint was NOT run"
fi

echo "== self-test"
seen=" "
for b in "$(command -v bash)" /bin/bash; do
  [ -x "$b" ] || continue
  # The single quotes are deliberate: the inner bash expands $BASH_VERSION.
  # shellcheck disable=SC2016
  v="$("$b" -c 'echo "$BASH_VERSION"')"
  case "$seen" in *" $v "*) continue ;; esac
  seen="$seen$v "
  echo "-- bash $v ($b)"
  out="$("$b" ./endstate --self-test 2>&1)"; rc=$?
  printf '%s\n' "$out"
  n="$(printf '%s\n' "$out" | grep -c '^  ok ')"
  if [ "$rc" -ne 0 ]; then failed "self-test under bash $v exited $rc"
  elif printf '%s\n' "$out" | grep -Eq '^ *(FAIL|SKIP)'; then failed "self-test under bash $v printed FAIL or SKIP lines"
  elif ! printf '%s\n' "$out" | grep -q '^self-test: PASS'; then failed "self-test under bash $v printed no PASS line"
  elif [ "$n" -lt "$MIN_CHECKS" ]; then failed "only $n checks passed under bash $v (want at least $MIN_CHECKS)"
  fi
done
[ "$seen" != " " ] || failed "no bash found to run the self-test"

if [ "${1:-}" = --live ]; then
  echo "== live control"
  ./endstate --control || failed "endstate --control"
fi

if [ "$status" -eq 0 ]; then echo "tests: PASS"; else echo "tests: FAIL"; fi
exit "$status"
