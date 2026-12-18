#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
variant=${1:-baseline}
target=${2:-finish}
[[ "$variant" =~ ^[a-zA-Z0-9_-]+$ ]] || exit 2
mkdir -p runs
docker run --rm --platform linux/amd64 -v "$PWD:/lab:ro" -v "$PWD/runs:/out" \
  openroad/orfs@sha256:28d98a8139c5091ea04ea367f86bf49bc197ec943e0a3c72cc8c7f141e8df9a9 \
  bash -ec '
  source env.sh
  cd flow
  sed "s/^set clk_period .*/set clk_period 500/" designs/asap7/gcd/constraint.sdc > /out/$1.sdc
  cp designs/src/gcd/gcd.v /out/gcd.v
  make DESIGN_CONFIG=./designs/asap7/gcd/config.mk WORK_HOME=/out FLOW_VARIANT="$1" \
    NUM_CORES=4 ASAP7_USE_VT="LVT RVT" CORNER=BC SDC_FILE=/out/$1.sdc \
    POST_CTS_TCL=/lab/post_cts.tcl "$2"
' bash "$variant" "$target" 2>&1 | tee -a "runs/$variant.log"
