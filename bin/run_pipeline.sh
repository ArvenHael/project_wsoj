#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
"$DIR/ingest.sh"
"$DIR/clean.sh"
"$DIR/gen_dashboard.sh"
