#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
docker run -e EXAMPLE="${1:-}" --rm --platform linux/amd64 -v "$PWD:/lab:ro" \
  openroad/orfs@sha256:28d98a8139c5091ea04ea367f86bf49bc197ec943e0a3c72cc8c7f141e8df9a9 \
  bash -ec 'source env.sh; cd flow; openroad -no_init -threads 4 -exit /lab/replay.tcl'
