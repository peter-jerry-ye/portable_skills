#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

fail() {
  echo "$*" >&2
  exit 1
}

require_files() {
  local file
  for file in "$@"; do
    [[ -f $file && -s $file && ! -L $file ]] || fail "Expected nonempty regular file: $file"
  done
}

check_skill() {
  local skill=$1 base=$1/assets/$2
  require_files "$skill/SKILL.md" "$skill/agents/openai.yaml" \
    "$skill/references/runtime.md" "$skill/references/usage.md" \
    "$base.wasm" "$base.wasm.sha256" "$base.version"
  grep -Fxq "name: $skill" "$skill/SKILL.md" || fail "Incorrect skill name: $skill"
  grep -Fxq "artifact: $2.wasm" "$base.version" || fail "Incorrect artifact: $base.version"
  grep -Fxq 'runtime: WASIp1' "$base.version" || fail "Expected WASIp1: $base.version"
}

check_artifact() {
  local wasm=$1 version=${1%.wasm}.version digest size
  # Hash the expected file, never a path supplied by the checksum file.
  if command -v sha256sum >/dev/null 2>&1; then
    digest=$(sha256sum < "$wasm")
  else
    digest=$(shasum -a 256 < "$wasm")
  fi
  digest=${digest%% *}
  printf '%s  %s\n' "$digest" "$wasm" | cmp -s - "$wasm.sha256" || fail "Incorrect checksum or path: $wasm.sha256"
  size=$(wc -c < "$wasm" | tr -d '[:space:]')
  grep -Fxq "size_bytes: $size" "$version" || fail "Incorrect size: $version"
  grep -Fxq "sha256: $digest" "$version" || fail "Incorrect digest: $version"
  wasm-tools validate "$wasm"
  echo "$wasm: OK"
}

smoke() (
  command -v jq >/dev/null || fail 'smoke requires jq'
  command -v wasmtime >/dev/null || fail 'smoke requires wasmtime'
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/portable-skills.XXXXXXXX")
  trap 'rm -rf -- "${tmp:?}"' EXIT
  mkdir "$tmp/csv" "$tmp/output" "$tmp/pii"

  printf 'item,units\napple,3\npear,\n' > "$tmp/csv/example.csv"
  wasmtime run -W timeout=10s --dir "$tmp/csv::data" --dir "$tmp/output::output" \
    pure-wasm-csv-skills/assets/csv.wasm profile data/example.csv \
    -f json -o output/profile.json </dev/null
  require_files "$tmp/output/profile.json"
  jq -se 'length == 1 and (.[0] |
          .file_info.rows == 2 and .file_info.columns == 2 and
          .columns.units.null_count == 1)' "$tmp/output/profile.json" >/dev/null ||
    fail 'Unexpected CSV profile'
  echo 'CSV profile: OK'

  printf 'Contact sample@example.invalid\n' > "$tmp/pii/ticket.txt"
  wasmtime run -W timeout=10s --dir "$tmp/pii::data" \
    portable-pii-wasm/assets/pii.wasm anonymize data/ticket.txt \
    --preset=customer_support '--replacement=<PII>' --format=json --report=safe \
    </dev/null > "$tmp/redacted.json"
  jq -se 'length == 1 and (.[0] |
          .text == "Contact <PII>\n" and
          [.findings[].entity_type] == ["EMAIL_ADDRESS"] and
          (tostring | contains("sample@example.invalid") | not))' \
    "$tmp/redacted.json" >/dev/null || fail 'Unexpected PII redaction or unsafe report'
  echo 'PII redaction: OK'
)

mode=${1:-all}
case "$mode" in
  shape|artifact|all|smoke) ;;
  *) echo "usage: $0 [shape|artifact|all|smoke]" >&2; exit 2 ;;
esac

require_files README.md AGENTS.md LICENSE NOTICE
check_skill pure-wasm-csv-skills csv
check_skill portable-pii-wasm pii
extra=$(find . -path ./.git -prune -o -name '*.wasm' \
  ! -path ./pure-wasm-csv-skills/assets/csv.wasm \
  ! -path ./portable-pii-wasm/assets/pii.wasm -print -quit)
[[ -z $extra ]] || fail "Unexpected Wasm artifact: $extra"
if [[ $mode != shape ]]; then
  check_artifact pure-wasm-csv-skills/assets/csv.wasm
  check_artifact portable-pii-wasm/assets/pii.wasm
fi
if [[ $mode == smoke ]]; then
  smoke
fi
