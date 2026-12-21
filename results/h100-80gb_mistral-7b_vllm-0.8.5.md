# Example result: 1x H100 80GB, Mistral 7B, vLLM 0.8.5

**Setup**
- GPU: 1x NVIDIA H100 80GB
- Model: Mistral-7B-Instruct-v0.3, BF16
- Server: vLLM 0.8.5, `--max-model-len 8192`, `--gpu-memory-utilization 0.90`, `--max-num-seqs 256`
- Workload: prompts of up to 500 tokens (built-in `sonnet` dataset), answers of exactly 250 tokens (`--ignore-eos`)
- Tested: December 2026

| Concurrent requests | Output tok/s (total) | Tok/s per request | TTFT mean (ms) | TTFT p95 (ms) | TPOT mean (ms) | ITL p99 (ms) | End-to-end mean (ms) |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1   | 139   | 139 | 14  | 16  | 7.1  | 7.5  | 1,792 |
| 4   | 549   | 137 | 16  | 23  | 7.2  | 7.7  | 1,820 |
| 16  | 1,865 | 117 | 26  | 39  | 7.6  | 8.7  | 1,927 |
| 32  | 3,420 | 107 | 35  | 63  | 8.4  | 9.8  | 2,116 |
| 64  | 6,178 | 97  | 60  | 115 | 9.5  | 13.2 | 2,431 |
| 128 | 8,360 | 65  | 144 | 239 | 14.3 | 66.7 | 3,716 |

**What it shows**
- From 1 to 64 concurrent requests, total output grows about 44x while each request slows only from 7.1 to 9.5 ms per token.
- From 64 to 128, total output grows only about 35%, while time per token rises by half and the slowest gaps (ITL p99) jump from 13 to 67 ms.
- So the "knee" for this workload is around 64 concurrent requests. Where you set your limit depends on your latency target.

These numbers are specific to this GPU, model, vLLM version, settings and synthetic workload. Measure your own.
