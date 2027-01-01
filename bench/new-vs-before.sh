#!/bin/bash
# new-vs-before.sh [ROUNDS=2]: the faster output layer and expert step against the finished setup, real server, short tuning text. results/26-new-*.jsonl
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
for m in lfm25 qwen36-iq4; do bench/serve.py bench/plans/26-new-$m.json --rounds "${1:-2}" --asks prose,code --warmup --fixed --idle 5 --out 26-new-$m 2>&1 | grep -vE '^ '; done
