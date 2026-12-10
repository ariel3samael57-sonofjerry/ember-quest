#!/usr/bin/env bash
# Ember Quest — 16 KB page-size compatibility check for AAB / APK (Worker D, v4)
#
# Why: Google Play requires apps targeting Android 15+ to support 16 KB memory
# page sizes. Two things must hold:
#   1. Every native .so must have its ELF LOAD segments aligned to 16 KB
#      (p_align >= 0x4000, and p_vaddr congruent to p_offset mod 0x4000).
#   2. Uncompressed .so entries in the APKs Play generates must be zip-aligned
#      to 16 KB (zipalign -P 16). An AAB itself is not zipalign-checked by
#      Play; bundletool/Play align generated APKs. So for an AAB this script
#      verifies (1) directly, and verifies (2) when bundletool is available
#      by building a universal APK and running zipalign -c -P 16 on it.
#      For an APK input it checks both directly.
#
# Usage:
#   bash play/check_aab_16kb.sh <file.aab|file.apk>
# Env:
#   BUNDLETOOL_JAR   path to bundletool-all-*.jar (optional; enables APK gen)
#   ANDROID_SDK      default ~/workspace/ember-quest/toolchain/android-sdk
#   JAVA_HOME        default ~/workspace/ember-quest/toolchain/jdk-17
#
# Exit code: 0 = PASS (all checks that could run passed), 1 = FAIL, 2 = usage/tool error.

set -u

FILE="${1:-}"
if [ -z "$FILE" ] || [ ! -f "$FILE" ]; then
  echo "usage: $0 <file.aab|file.apk>" >&2
  exit 2
fi
FILE="$(cd "$(dirname "$FILE")" && pwd)/$(basename "$FILE")"

ANDROID_SDK="${ANDROID_SDK:-$HOME/workspace/ember-quest/toolchain/android-sdk}"
JAVA_HOME="${JAVA_HOME:-$HOME/workspace/ember-quest/toolchain/jdk-17}"
PAGE=16384

for tool in unzip readelf; do
  command -v "$tool" >/dev/null 2>&1 || { echo "ERROR: $tool not found" >&2; exit 2; }
done

# Locate zipalign (prefer newest build-tools).
ZIPALIGN=""
for d in "$ANDROID_SDK"/build-tools/*/; do
  [ -x "${d}zipalign" ] && ZIPALIGN="${d}zipalign"
done
[ -n "$ZIPALIGN" ] && echo "zipalign: $ZIPALIGN" || echo "zipalign: NOT FOUND (zip-alignment check will be skipped)"

WORK="$(mktemp -d /tmp/eq16kb.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

FAIL=0
CHECKED=0

# --- .so LOAD alignment check -------------------------------------------------
check_so() {
  local so="$1"
  local name="${so##*/}"
  local bad=0 nload=0
  # Parse LOAD rows with awk: offset=$2 vaddr=$3 align=$NF (flags may be "R E").
  local rows
  rows="$(readelf -lW "$so" 2>/dev/null | awk '$1=="LOAD"{print $2, $3, $NF}')"
  if [ -z "$rows" ]; then
    echo "  FAIL $name: no LOAD segments parsed (not a valid ELF?)"
    FAIL=1; return
  fi
  while read -r off vaddr align; do
    nload=$((nload+1))
    local off_n=$((off)) vaddr_n=$((vaddr)) align_n=$((align))
    if [ "$align_n" -lt "$PAGE" ]; then
      echo "  FAIL $name: LOAD p_align=$align (< 0x4000) offset=$off vaddr=$vaddr"
      bad=1
    fi
    if [ $((vaddr_n % PAGE)) -ne $((off_n % PAGE)) ]; then
      echo "  FAIL $name: LOAD not 16K-congruent offset=$off vaddr=$vaddr"
      bad=1
    fi
  done <<< "$rows"
  CHECKED=$((CHECKED+1))
  if [ "$bad" -eq 0 ]; then
    echo "  PASS $name: $nload LOAD segment(s), all 16 KB aligned"
  else
    FAIL=1
  fi
}

check_zipalign() {
  local apk="$1"
  if [ -z "$ZIPALIGN" ]; then
    echo "  SKIP zipalign: tool not found"
    return
  fi
  echo "  zipalign -c -P 16 on ${apk##*/}:"
  if "$ZIPALIGN" -c -P 16 -v 4 "$apk" > "$WORK/zipalign.log" 2>&1; then
    grep -E "Verification" "$WORK/zipalign.log" | sed 's/^/    /'
    echo "  PASS zipalign 16 KB"
  else
    tail -5 "$WORK/zipalign.log" | sed 's/^/    /'
    echo "  FAIL zipalign 16 KB"
    FAIL=1
  fi
}

echo "== Ember Quest 16 KB check: $FILE =="

case "$FILE" in
  *.aab)
    echo "-- AAB: extracting native libraries --"
    (cd "$WORK" && unzip -q -o "$FILE" 'base/lib/*' 2>/dev/null)
    mapfile -t SOS < <(find "$WORK" -name '*.so' | sort)
    if [ "${#SOS[@]}" -eq 0 ]; then
      echo "FAIL: no .so found under base/lib/ in AAB"; exit 1
    fi
    for so in "${SOS[@]}"; do check_so "$so"; done

    # Zip alignment via bundletool-generated universal APK, if available.
    BT="${BUNDLETOOL_JAR:-}"
    if [ -z "$BT" ]; then
      BT="$(find "$HOME/workspace/ember-quest" -maxdepth 4 -name 'bundletool*.jar' 2>/dev/null | head -1)"
    fi
    if [ -n "$BT" ] && [ -x "$JAVA_HOME/bin/java" ]; then
      echo "-- bundletool found ($BT): building universal APK for zipalign check --"
      if "$JAVA_HOME/bin/java" -jar "$BT" build-apks --bundle="$FILE" \
           --output="$WORK/universal.apks" --mode=universal > "$WORK/bt.log" 2>&1; then
        (cd "$WORK" && unzip -q -o universal.apks universal.apk)
        check_zipalign "$WORK/universal.apk"
      else
        echo "  WARN bundletool build-apks failed (see log); zipalign check skipped"
        tail -3 "$WORK/bt.log" | sed 's/^/    /'
      fi
    else
      echo "-- bundletool not available: zip-entry alignment NOT verified here."
      echo "   Play/bundletool aligns generated APKs; the .so LOAD check above is"
      echo "   the binding constraint. Re-run with BUNDLETOOL_JAR set for full cover."
    fi
    ;;
  *.apk)
    echo "-- APK: extracting native libraries --"
    (cd "$WORK" && unzip -q -o "$FILE" 'lib/*' 2>/dev/null)
    mapfile -t SOS < <(find "$WORK" -name '*.so' | sort)
    if [ "${#SOS[@]}" -eq 0 ]; then
      echo "FAIL: no .so found under lib/ in APK"; exit 1
    fi
    for so in "${SOS[@]}"; do check_so "$so"; done
    check_zipalign "$FILE"
    ;;
  *)
    echo "ERROR: expected .aab or .apk" >&2; exit 2 ;;
esac

echo "== RESULT: $([ "$FAIL" -eq 0 ] && echo PASS || echo FAIL) ($CHECKED .so checked) =="
exit "$FAIL"
