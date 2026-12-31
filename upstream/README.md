# Bugs in other projects that affected us

Written so that each file makes sense by itself, without the chat it came from. **None of these has been reported by us yet.**
Before reporting: try the newest version, search again for an existing report, and reread the "Not proven" part.

| File | Project | Bug | Already known upstream? | Ready to report? |
|---|---|---|---|---|
| [i915-20s-timeout.md](i915-20s-timeout.md) | Linux kernel, `i915` | Work over 20 seconds is cancelled, and programs are told it succeeded | Yes, with a proposed fix | We can add our data to the existing reports |
| [llamacpp-flash-attention-intel.md](llamacpp-flash-attention-intel.md) | llama.cpp, Vulkan | Flash attention is slower than ordinary attention on Intel graphics without matrix cores | Not searched yet | Not yet, the cause is still being narrowed down |
| [llamacpp-silent-garbage.md](llamacpp-silent-garbage.md) | llama.cpp, Vulkan | Nothing limits how long submitted work takes, so the kernel bug becomes wrong text | Yes, #32370 | We can offer our experimental patch and its limits |

Bugs in WebUI-Local itself, and lessons, are in [LESSONS.md](../LESSONS.md).

## Our system
| | |
|---|---|
| Computer | Framework Laptop 12 (13th Gen Intel Core), firmware 03.09, 2 x 16 GB |
| Processor | Core i5-1334U |
| Graphics | Raptor Lake-P UHD, PCI `8086:a721` rev 04, driver `i915`; Vulkan name `Intel(R) Graphics (RPL-U)`, no cooperative matrix, 49,152 bytes of shared memory |
| System | Fedora 45, kernel 7.3.11-300.fc45.x86_64, Secure Boot on |
| Mesa | 26.3.3-1.fc45 (test container `dev/Containerfile`) |
| llama.cpp | `5f73971935fcf0c8a5fbd422d6423b9213c26948` (2026-12-28), GCC 16.2.1, glslc 2026.4 |
| Models | `Qwen3.6-35B-A3B-UD-IQ4_XS.gguf`, `LFM2.5-24B-A2B-UD-Q4_K_XL.gguf` |

The long test prompt is `bench/long.txt` (about 24,000 tokens). It is a copy of part of llama.cpp's documentation (MIT licence, the ggml authors).
