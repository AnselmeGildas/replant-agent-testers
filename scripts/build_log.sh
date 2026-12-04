#!/usr/bin/env bash
# Run on YOUR machine: downloads and decrypts the build log of a run, which
# collect.sh leaves out. Usage: bash scripts/build_log.sh <run_id> [android|ios]
# If runs/<run_id>/enc/build-log-<platform>.* are already there, gh is not needed.
set -euo pipefail
RUN=$1; PLATFORM=${2:-android}
name=build-log-$PLATFORM
ENC=runs/$RUN/enc; OUT=runs/$RUN/$name
# owner/name from the git remote, so decrypting needs no gh
REPO=$(git remote get-url origin | sed -E 's#^.*github\.com[:/]##; s#\.git$##')
PRIV=${PRIV:-$HOME/.mobile-agent-testers/${REPO//\//_}.pem}
[ -f "$PRIV" ] || { echo "Private key not found: $PRIV"; exit 1; }
if [ ! -f "$ENC/$name.key.bin" ]; then
  command -v gh >/dev/null || export PATH="$PATH:/c/Program Files/GitHub CLI"
  mkdir -p "$ENC"; gh run download "$RUN" -n "$name" -D "$ENC"
fi
rm -rf "$OUT"; mkdir -p "$OUT"
pass=$(openssl pkeyutl -decrypt -inkey "$PRIV" -pkeyopt rsa_padding_mode:oaep -in "$ENC/$name.key.bin")
openssl enc -d -aes-256-cbc -pbkdf2 -in "$ENC/$name.tgz.enc" -pass "pass:$pass" -out "$OUT/log.tgz"
# built by a job that ran the app's build: refuse members that escape the folder, and symlinks
if tar tzf "$OUT/log.tgz" | grep -E '(^|/)\.\.(/|$)|^/' >/dev/null || tar tvzf "$OUT/log.tgz" | grep -E '^l' >/dev/null; then
  rm -f "$OUT/log.tgz"; echo "refusing: unsafe archive"; exit 1
fi
tar xzf "$OUT/log.tgz" -C "$OUT"; rm -f "$OUT/log.tgz"
echo "Build log decrypted into $OUT:"; find "$OUT" -type f
