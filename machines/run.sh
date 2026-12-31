#!/bin/bash
# run.sh SUFFIX [TURN]: machines/final.sh with its output in results/final-SUFFIX.log
cd "$(dirname "$0")/.." && exec machines/final.sh "$@" >>"results/final-$1.log" 2>&1
