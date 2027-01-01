#!/bin/bash
# i7-all.sh: what llm-final runs after the switch: the six rounds (machines/final2-rounds.sh), then machines/after-rounds-i7.sh.
cd "$(dirname "$0")/.." || exit 1
machines/final2-rounds.sh i7-1370p && grep -q "variants that failed before done" results/final2-i7-1370p.log && exec machines/after-rounds-i7.sh
