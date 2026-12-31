# llama.cpp, Vulkan: soft_max over more than 16,384 columns can use a wrong maximum

- Found 2026-12-31 by reading, at commit `5f73971935fcf0c8a5fbd422d6423b9213c26948`. Not yet shown with a failing test on unpatched code, not reported, upstream not searched for it.
- Files: `ggml/src/ggml-vulkan/vulkan-shaders/soft_max_large2.comp` and `soft_max_large3.comp`.

## The error
The reduction across the workgroup reads

    vals[tid] = max(max_val, vals[tid + s]);

`max_val` is the invocation's own first value, so every round throws away what `vals[tid]` had collected in the rounds before. Invocation 0 ends with the maximum over the blocks 0, 1, 3, 7, 15, 31, ... only. `soft_max.comp` and `soft_max_large1.comp` have it right: `max(vals[tid], vals[tid + s])`.

## What it does
The same wrong maximum is used for all columns, so the result is still right after dividing by the sum, as long as `exp(x - max)` does not overflow. It breaks when the true maximum is more than about 88 larger, or when exactly those blocks are masked out: then the maximum is -inf and the result is inf or NaN.

## Second point, a matter of definition
A row in which everything is masked gives 0/0 = NaN. That is also what a plain softmax gives, but flash attention returns zeros there. Code that builds flash attention out of soft_max, as our patch does, needs zeros.

## Fix
In `patches/src-app.patch`, with flash attention tests at 2,560 and 20,480 cells that hide all or most of the row.
