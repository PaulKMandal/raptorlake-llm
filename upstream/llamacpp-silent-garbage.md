# llama.cpp Vulkan: long graphs become wrong text on i915

**Project:** llama.cpp, `ggml/src/ggml-vulkan`. **Known as:** https://github.com/ggml-org/llama.cpp/issues/32370. **System:** see [README.md](README.md).

The kernel bug is described in [i915-20s-timeout.md](i915-20s-timeout.md). This file is about llama.cpp's side: it queues a whole graph without limiting how long that takes, and shows no error when results are missing.

## From the discussion there, not checked by us
A commenter points out that llama.cpp's last wait uses `getFenceStatus`, which in Mesa does not check for a lost device, so a reset can look like success. The same comment says that checking would still not catch the 20-second timeout on current kernels.

## Our experimental patch
`patches/src-drain.patch` (against the commit in README) adds:
- `GGML_VK_DRAIN_SUBMITS=N`: wait for the graphics chip after every N submissions. Use it with `GGML_VK_DISABLE_ASYNC=1`.
- `GGML_VK_DRAIN_LOG=MS`: name the operations in any wait longer than MS milliseconds. This is how the slow attention step was found.

| 24,000 tokens, `-ub 2048`, flash attention on | Cancelled | Reply | Read (tokens/s) |
|---|---|---|---|
| LFM2.5, N=4 | 0 | correct | 84.5 |
| Qwen3.6, N=4 | 35 | `3333` | not valid |
| Qwen3.6, N=1 | 2 | a stray `#!`, then sensible | 24.2 |

## Limits
- It cannot help when one operation takes 20 seconds by itself.
- The work estimate that decides where to cut (`ggml_vk_get_node_flops`) assumes that all operations run at the same speed. Flash attention runs roughly ten times slower than matrix products here, so pieces with attention take far longer than estimated. Limiting by measured time would be sturdier.
- It switches off graph replay for the graphs it waits in.

The patch also holds the experiments for the attention bug, so those need to be taken out before offering it.
