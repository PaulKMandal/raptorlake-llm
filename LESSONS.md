# Bugs hit and lessons learned

A reference for later work. Hardware: Core i5-1334U with its built-in Intel graphics (no matrix cores), 32 GB, Fedora 45, `i915` driver.
Dates and raw numbers are in `JOURNAL.md` and `results/`. Add to this file whenever something new turns up. Fuller reports on bugs in other projects are in `upstream/`. Status is as of 2026-12-31.

## Bugs

### 1. The Intel graphics driver cancels long work and reports success
- **Where:** Linux `i915`; described in llama.cpp issue #32370.
- **Symptom:** replies such as `#!#!#!`, `3333` or blank lines on long prompts, or one stray token at the start of a good reply. Reading speed can look too high, because cancelled work takes no time. The program sees no error.
- **Cause:** work that has not finished 20 seconds after it was submitted is cancelled (`CONFIG_DRM_I915_REQUEST_TIMEOUT=20000`). Time spent waiting behind other work seems to count too.
- **How to see it:** `journalctl -k | grep "Fence expiration"`. Searching for "hang" or "reset" finds nothing.
- **Status:** open in the kernel. `i915.request_timeout_ms=0` at boot removes the limit, but needs administrator rights and a restart, and Secure Boot most likely blocks changing it on a running system. We keep each piece of work short instead.

### 2. Flash attention is slow on Intel graphics without matrix cores
- **Where:** llama.cpp's Vulkan backend, `flash_attn.comp` and its Intel settings in `get_fa_tuning_params_scalar`.
- **Symptom:** about 70 to 125 GFLOPS, where matrix products on the same chip reach about 1,000. With `qwen36-iq4`, one step reached 19.9 seconds at 24,000 tokens, which sets off bug 1.
- **Found so far:** the compiled shader is 8 lanes wide and runs out of registers (24 spills, 87 fills). The Intel rule of one row per thread, chosen on an Arc A770, also means each loaded value serves only one row. Letting each loaded value serve two rows (`row_split` 4) cut one step at 4,096 tokens from 1.1 to 1.6 seconds down to 0.9, even with more spills. Removing the spills alone, with smaller blocks, helped little. Most of the gap is still unexplained.
- **Status:** fixed in `patches/src-drain.patch` (one long run so far). For batches of 64 or more, flash attention now runs on the matrix shaders inside the same operation, in pieces of at most 256 MB of scores; small batches keep the old shader. 24,000 tokens with `qwen36-iq4`: 63.0 tokens a second read and 4.86 written, against 24.2 and 4.64 before, and 59.5 and 2.34 with flash attention off.

### 3. Neither model loaded on graphics in WebUI-Local
- **Cause:** the image's Mesa 25.0.7 offers 15.5 GiB of graphics memory; Mesa 26.1.6 offers 23.3 GiB.
- **Status:** fixed on the `raptorlake-tuning` branch by taking Mesa from `trixie-backports`; not in the live app yet.

### 4. A model's own settings were overridden by the general ones
- **Where:** WebUI-Local, `server/models.py`.
- **Status:** fixed on `raptorlake-tuning`: a model's `args` now come after the general options, and `LLAMA_ARGS` last.

## Patches tried for bug 1
| Setting | Result on 24,000 tokens |
|---|---|
| `-ub 2048`, no patch | garbage from both models |
| Wait after every 4 submissions (`GGML_VK_DRAIN_SUBMITS=4`) | `lfm25` correct, 84.5 tokens a second; `qwen36-iq4` garbage |
| Wait after every submission (`=1`), flash attention on | `qwen36-iq4` still loses 2 pieces: a single step is too long |
| Wait after every submission (`=1`), flash attention on, two rows per thread | `qwen36-iq4` correct, 36.2 tokens a second |
| Wait after every submission (`=1`), flash attention off | `qwen36-iq4` correct |

Waiting only helps while every single step is well under 20 seconds.

## Lessons about measuring
- **Read the reply as well as the speed,** and check the kernel log after every graphics run. `bench/serve.py` marks runs with cancelled work as `INVALID`.
- **Test long prompts.** Settings that were fastest and correct at 2,200 tokens gave garbage at 24,000.
- **Use real text.** Dynamic work sharing did not help on real text.
- **Test one operation by itself** (`bench/attn.sh`, seconds) before running whole prompts (10 to 15 minutes).
- **Look at the whole log before naming a cause.** Two theories here were wrong: that attention slows down disproportionately with length (it grows in line with it), and that reads falling out of the cache cause it (larger blocks did not help).
- **Test an operation the way the program uses it.** llama-server gives flash attention a list of K/V rows. Our first single-step test did not, so a fix looked five times faster there and changed nothing in the server.
- **`test-backend-ops perf` can run into the 20-second limit too:** it repeats an operation in one job. Check for cancelled work there as well before believing a timing.
- **Lowering a threshold can expose old faults.** Letting the new attention code take batches from 4 queries made two existing tests reach it, and they showed a NaN that had been there for larger batches too. Test edge cases (rows with everything masked) at every size a path can take.
- **Check that a switch applies to this chip.** The flash attention "flip" switch only works with matrix cores.
- **Ask the compiler early:** `GGML_VK_PIPELINE_STATS=flash_attn` shows spills and width at once.
- **Timings vary:** the same step took 4.4 or 6.9 seconds at the same clock speed, cause unknown. Repeat before trusting small differences. Overheating was ruled out over five minutes (1250 MHz, about 70 C).
- **`GGML_VK_PERF_LOGGER` sends each batch as one job,** so it runs into the 20-second limit itself with large batches.

## Lessons about speed on this processor
- **Writing on the processor is best with 6 threads, reading with 12.** Writing is limited by memory, so more threads only compete for it.
- **Two draft tokens are best** for `qwen36-iq4` on graphics; three or four are slower.
- **No gain:** pinning to cores, `--poll`, Clang instead of GCC, reading on graphics while writing on the processor.

## Lessons about tools
- Rootless Podman here cannot limit processor cores (`--cpuset-cpus` fails).
- A long command pasted into a terminal can break where it wraps; use a script.
- llama.cpp pull request #470 of the unslothai fork is AGPL. It was only tested locally and is not copied here.

## Control setups must share everything but the thing tested
- **What went wrong:** the plain llama.cpp comparison ran in the development container, with another graphics driver, compiler and system library than our setup. It was noted for the report instead of being fixed at once.
- **Rule:** before a comparison starts, list the differences between both sides by version and checksum, and remove every one that is not being tested. If one is found later, tell the owner at once.

## A stopped graphics program keeps its memory for a while
- **What happened:** after a forced stop in the middle of graphics work, about 10 GB or more stayed taken until the driver gave up on that work. Loading the next model at once ran the laptop out of memory, and the system closed the user's programs.
- **Rule:** before loading a model, wait until the memory is free, and refuse otherwise. Mark test programs to be closed first (`--oom-score-adj 1000`). When fixing such a fault, look for every script that loads a model, not only the one that failed.
