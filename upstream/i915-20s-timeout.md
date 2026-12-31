# i915: work over 20 seconds is cancelled and reported as successful

**Project:** Linux kernel, `drivers/gpu/drm/i915`. **System:** see [README.md](README.md).

## Known reports
- llama.cpp issue: https://github.com/ggml-org/llama.cpp/issues/32370
- Mesa issue: https://gitlab.freedesktop.org/mesa/mesa/-/work_items/16166
- Proposed kernel fix, December 2026: https://lists.freedesktop.org/archives/dri-devel/2026-December/625068.html, and version 2: https://lists.freedesktop.org/archives/dri-devel/2026-December/626830.html
- 2021 kernel patch series linked from the llama.cpp issue: https://lore.kernel.org/all/20210318170419.2107512-1-tvrtko.ursulin@linux.intel.com/T/

We have not tested the proposed fix.

## What happens
Compute work that has not finished 20 seconds after submission (`CONFIG_DRM_I915_REQUEST_TIMEOUT=20000`) is cancelled. The Vulkan program gets no error and goes on with missing results. In llama.cpp that turns into text such as `#!#!#!` or `3333`.

The kernel log is the only sign:

    kernel: Fence expiration time out i915-0000:00:02.0:llama-server[293238]:91ba!

All of ours, with times: [evidence/i915-fence-expiration.log](evidence/i915-fence-expiration.log).

## Reproduce
1. Build llama.cpp with `-DGGML_VULKAN=ON`.
2. `llama-server -m Qwen3.6-35B-A3B-UD-IQ4_XS.gguf -ngl 99 -c 32768 -fa on -b 2048 -ub 2048 --spec-type draft-mtp --spec-draft-n-max 2`
3. Send `bench/long.txt` followed by a question, then read the reply and `journalctl -k | grep "Fence expiration"`.

## Our results (24,000 tokens, one run each)
| Model and settings | Cancelled | Reply |
|---|---|---|
| Qwen3.6, `-ub 2048` | 50 | `#!#!#!` |
| Qwen3.6, `-ub 512` | 80 | looks sensible, not to be trusted |
| LFM2.5, `-ub 2048` | 22 | blank lines |
| LFM2.5, `-ub 512` | 0 | correct |
| Qwen3.6, `-ub 2048`, waiting after every submission | 2 | a stray `#!`, then sensible |

In the last row, one operation alone took 19.9 seconds, so no program can avoid the limit just by waiting between operations.

## Ways round it
- `i915.request_timeout_ms=0` at boot. Not tried by us. Writing the setting under `/sys/kernel/debug` is probably blocked by Secure Boot's lockdown.
- Keep every piece of work far below 20 seconds.
