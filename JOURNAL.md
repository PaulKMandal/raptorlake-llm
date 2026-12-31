# Work journal

Goal: the fastest prompt reading and generation for `qwen36-iq4` and `lfm25` on an i5-1334U (2P+8E, AVX-VNNI, UHD graphics, 31 GB).

## State
- 2026-12-30: models downloading, WebUI-Local image building.

## Queue
1. Baseline: stock WebUI-Local settings, prompt reading and generation, both models.
2. CPU only against Vulkan against a split; thread counts and P/E core pinning.
3. Compiler: native build, newer GCC, Clang, LTO, against the portable build.
4. Batch sizes, flash attention, KV cache types, mmap/mlock/huge pages.
5. Speculative decoding: MTP depth, n-gram drafts.
6. Newer llama.cpp and Mesa; Intel's own backends (SYCL, OpenVINO).
7. Kernel-level changes in llama.cpp, guided by profiles.
8. Power profile and thermals.

## Rules
- Never pause or stop because of battery or power (user, 2026-12-30). Record the power state with each result and carry on.
- Commit and push constantly (user, 2026-12-30). `dev/autosave.sh` runs every 5 minutes; also run it after each result.
