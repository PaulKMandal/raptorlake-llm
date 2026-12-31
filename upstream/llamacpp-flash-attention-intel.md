# llama.cpp Vulkan: flash attention is slower than ordinary attention on Intel graphics without cooperative matrix

**Project:** llama.cpp, `ggml/src/ggml-vulkan`. **System:** see [README.md](README.md).

## What happens
Reading a prompt is much slower with `-fa on` than with `-fa off`. Qwen3.6-35B-A3B IQ4_XS, 24,003 tokens, `-ub 2048`, waiting after every submission, one run each:

| | Read (tokens/s) | Write (tokens/s) | Work cancelled by the kernel |
|---|---|---|---|
| `-fa on` | 24.2 | 4.64 | 2 |
| `-fa on`, `GGML_VK_FA_TILE=8,4,32` | 36.2 | 4.58 | 0 |
| `-fa off` | 59.5 | 2.34 | 0 |

One `FLASH_ATTN_EXT` (16 heads of 256, 2 K/V heads, f16, 2,048 rows) grows in line with the context, up to 9.7 seconds at 20,480 tokens and 12 to 20 seconds in the last batch. That is long enough to set off [the i915 timeout](i915-20s-timeout.md).

It reaches 70 to 125 GFLOPS. `MUL_MAT` with q8_0 weights reaches about 1,000 on the same chip (`results/profile-*.txt`). The two are not the same kind of work, so this shows room to improve, not an exact target.

## Reproduce with one operation
`patches/src-drain.patch` adds this model's case to `test-backend-ops`, plus an experimental `GGML_VK_FA_TILE=ROWS,ROW_SPLIT,COLS`:

    test-backend-ops perf -b Vulkan0 -o FLASH_ATTN_EXT -p 'hsk=256,hsv=256,nh=2,.*kv=4096,nb=2048,'

`GGML_VK_PIPELINE_STATS=flash_attn` prints what the compiler made of the shader. `bench/tiles.sh` runs it for several block shapes.

## Found so far
The chip uses the scalar shader (`flash_attn.comp`). In `get_fa_tuning_params_scalar`, Intel gets `row_split = block_rows`, with the comment "One row per thread avoids register spills on Arc A770". So a loaded K or V value is used for one row only. At 4,096 tokens of context:

| Rows, split, columns | Seconds | Spills / fills |
|---|---|---|
| 8, 8, 32 (built in) | 1.12, 1.48, 1.64 | 24 / 87 |
| 8, 8, 16 | 1.09 | 0 / 0 |
| 8, 4, 16 | 1.03 | 252 / 450 |
| 16, 8, 16 | 0.93 | 270 / 489 |
| 8, 4, 32 | 0.94, 0.87 | 293 / 521 |
| 8, 2, 32 | 5.06 | 1371 / 2970 |
| 16, 4, 32 | 6.03 | 1954 / 4203 |

All of them compile to 8 lanes. More results are added to `results/tiles.txt`.

## Our fix
Changing the block shape gave at most 1.9 times. Narrower blocks and staging K and V in shared memory were slower. What worked: `ggml_vk_flash_attn_matmul` in `patches/src-drain.patch`. For 64 or more queries on Intel without cooperative matrix it gathers the listed K/V rows, then runs K x Q, softmax and V x scores with the existing matmul and softmax shaders, in chunks of queries so that the scores take at most 256 MB.

- 24,003 tokens in llama-server: reads 63.0 tokens/s, writes 4.86, nothing cancelled (one run, waiting after every 4 submissions).
- llama.cpp's f16 attention tests pass: 3160 of 3160 for plain K/V, and 42 of 42 new cases, 18 of them with row lists.
- llama-server passes row lists (`ggml_flash_attn_ext_rows`), so test with those.

## Not proven
- Whether the cause is llama.cpp's block shape, the way the shader is written, or Mesa's compiler. If it is Mesa, the report belongs there.
- Timings of the built-in shape vary a lot between runs, cause unknown.
- Only one chip has been tested, and the newest llama.cpp has not been compared.
