# Portable Skills

[![skills.sh](https://skills.sh/b/peter-jerry-ye/portable_skills)](https://skills.sh/peter-jerry-ye/portable_skills)

Portable Skills packages small, sandboxed Wasm tools for safe first-pass work
with local files.

The goal is simple: when you receive a file that you do not fully trust yet,
inspect a copy in a constrained environment first. Wasmtime's `--dir` grants
access to an entire directory tree, **including possible writes to inputs**.
Use disposable copies, separate outputs, and review reports before moving
data into larger tools or workflows.

## Install With `skills`

You need a WASIp1 runtime to run either tool. Install
[Wasmtime](https://wasmtime.dev/) from a trusted distribution and check
`wasmtime --version`. Installing a skill does not install the runtime.

For online installation, the optional Vercel `skills` CLI can discover both
skills. `npx` may download and run code; review the package first. List the
skills, then choose the command for the one you want:

```sh
npx skills add peter-jerry-ye/portable_skills --list
npx skills add peter-jerry-ye/portable_skills --skill pure-wasm-csv-skills
npx skills add peter-jerry-ye/portable_skills --skill portable-pii-wasm
```

## Install offline

From a trusted checkout, [verify the artifacts](#artifact-checks) first.
Copy the complete `pure-wasm-csv-skills/` or `portable-pii-wasm/` directory
into the skills directory supported by your agent, keeping its name and
subdirectories intact. No Node installation is needed for manual use.
Reload your agent and check that the selected name is available.

Examples below run from the checkout root. For an installed copy, point
`wasm` at the selected skill's `assets/` file instead. To check the runtime
without granting any file access, run the matching command:

```sh
wasmtime run pure-wasm-csv-skills/assets/csv.wasm --help
wasmtime run portable-pii-wasm/assets/pii.wasm capabilities --format=json
```

Before the file examples, prepare a dedicated `data/` directory with only
the input copy and an empty `output/` directory for generated files.

## Included Skills

Each skill can be installed and used independently. Start with the skill that
matches the file-handling task; do not combine them unless the user explicitly
needs both tabular-data review and PII review.

### `pure-wasm-csv-skills`

Inspect, clean, validate, summarize, and visualize tabular data.

Use it for:

- checking shape, columns, missing values, distributions, and correlations;
- creating cleaned derivative CSV files without changing the original input;
- generating profile, audit, intake, schema, and quality reports;
- triaging supported workbooks and exporting recommended sheets, native XLSX
  tables, or cached regions to CSV;
- producing reviewable HTML chart and dashboard artifacts.

Start here when the user's file is a table or workbook-like artifact:

```sh
wasm=pure-wasm-csv-skills/assets/csv.wasm
wasmtime run --dir ./data::data --dir ./output::output "$wasm" profile data/input.csv -f json -o output/profile.json
```

### `portable-pii-wasm`

Detect, review, anonymize, and sanitize supported PII in local text artifacts.

Use it for:

- checking files before sharing them in chats, issues, PRs, or vendor handoffs;
- scanning directory trees and writing safe manifests;
- scanning staged or saved unified diffs for supported PII on added lines;
- redacting logs, tickets, configs, JSON, CSV, Markdown, and text files;
- applying repeatable PII policies for presets, entity labels, thresholds, and
  file-tree rules, plus optional user-supplied rule packs;
- optionally adding model-backed span candidates through the same `pii.wasm`
  entry point when the user supplies a local model bundle.

Start here when the user's task is safe-share review or redaction:

```sh
wasm=portable-pii-wasm/assets/pii.wasm
wasmtime run --dir ./data::data "$wasm" check data/ticket.txt --preset=customer_support --format=json --report=safe
```

`check` can exit nonzero on findings. Inspect the report to distinguish
findings from an error. No findings is not a guarantee of anonymity.

## Safety Model

Portable Skills are designed around explicit access:

- run the bundled Wasm artifact with a WASIp1-capable runtime;
- grant file access with explicit host-to-guest directory preopens;
- keep input and output directories separate when possible;
- treat generated reports, cleaned files, charts, dashboards, manifests, and
  redacted copies as derivative review artifacts.

The examples use `wasmtime` because its `--dir host::guest` syntax makes
preopens explicit. If `wasmtime` is unavailable, the skill references include
install guidance plus tested fallback patterns for WasmEdge, conditional
WAMR/iwasm use, and troubleshooting notes for Python-hosted runtime
experiments.

CSV example:

```sh
wasm=pure-wasm-csv-skills/assets/csv.wasm
wasmtime run --dir ./data::data --dir ./output::output "$wasm" profile data/input.csv -f json -o output/profile.json
```

PII example:

```sh
wasm=portable-pii-wasm/assets/pii.wasm
wasmtime run --dir ./data::data --dir ./output::output "$wasm" scan data --preset=error_report --manifest=output/pii-report.json --format=json --report=safe
```

If runtime path mapping is confusing, create `data` and `output` under the
current directory. For PII model-backed workflows, also create `model`. Then
map them as `./data::data`, `./output::output`, and, when needed,
`./model::model`.

Do not silently replace these workflows with Python CSV/PII libraries,
LibreOffice, shell CSV pipelines, containers, network PII services, or
non-sandboxed parsing when a runtime is missing. Install or select a compatible
WASIp1 runtime first.

## Artifact Checks

Every bundled `.wasm` has a sibling `.wasm.sha256` file and a user-facing
`.version` manifest. Verify checksums from the repository root:

```sh
shasum -a 256 -c pure-wasm-csv-skills/assets/csv.wasm.sha256
shasum -a 256 -c portable-pii-wasm/assets/pii.wasm.sha256
```

If `wasm-tools` is installed, structural validation should also pass:

```sh
wasm-tools validate pure-wasm-csv-skills/assets/csv.wasm
wasm-tools validate portable-pii-wasm/assets/pii.wasm
```

For both packages together, run `./scripts/ci.sh all` from a reviewed
checkout. This checks package files, sizes, digests and Wasm structure
without executing either artifact. It needs Bash, `sha256sum` or `shasum`,
and `wasm-tools`. Matching checksums show consistency, not provenance.

To also exercise both tools offline, run `./scripts/ci.sh smoke` with
Wasmtime and `jq` installed. It repeats the checks, profiles a synthetic
two-row table and verifies that a synthetic email is replaced and absent
from the safe report. Only temporary fixture directories are preopened;
no user files or model bundle are needed.

## Boundary

These skills are for portable, sandboxed first-pass file work. They do not
replace full spreadsheet applications, notebook environments, native chart
renderers, document parsers, network PII services, or domain-specific human
review.
