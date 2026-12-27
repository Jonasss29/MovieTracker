#!/bin/sh
# Measures frame times: tool/bench.sh <build> <name> [arguments of the probe]. Runs one after the other, never side by side.
cd "$(dirname "$0")/.." || exit 1
art="$(cd .. && pwd -W 2>/dev/null || pwd)/.test-artifacts/runde-6"; build=$1; name=$2; shift 2
"./build/windows/x64/runner/$build/design_probe.exe" --size=1498x756 --controls=false "--bench=$art/bench-$name.json" "--label=$name" "$@" > "$art/bench-$name.log" 2>&1
node -e "
const r=JSON.parse(require('fs').readFileSync(process.argv[1])), f=a=>a.map(x=>x.toFixed(1)).join(' / ');
for(const [k,v] of Object.entries(r.runs)) if(!v.build) console.log(r.label.padEnd(16),k,JSON.stringify(v)); else console.log(r.label.padEnd(16),k.padEnd(38),'in time',v.inTimePercent.toFixed(1).padStart(5)+' %','of',String(v.frames).padStart(3),' build p50/p99/max',f([v.build.p50,v.build.p99,v.build.max]),' raster',f([v.raster.p50,v.raster.p99,v.raster.max]))" "$art/bench-$name.json"
