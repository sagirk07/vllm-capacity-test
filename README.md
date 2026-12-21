# vLLM capacity test

**How many users can one GPU serve before they feel it?**

Before you launch a chatbot, RAG assistant or AI agent, test the model server behind it. vLLM already ships a benchmark tool for this inside its image. This repo wraps it into a 5-minute test on Kubernetes or OpenShift: the same workload at 1, 4, 16, 32, 64 and 128 concurrent requests, with one summary table at the end.

## Example result

1x H100 80GB, Mistral 7B, vLLM 0.8.5, prompts of up to 500 tokens, answers of 250 tokens:

| Concurrent requests | Output tok/s (total) | Tok/s per request | TTFT mean (ms) | ITL p99 (ms) | End-to-end mean (ms) |
|---:|---:|---:|---:|---:|---:|
| 1   | 139   | 139 | 14  | 7.5  | 1,792 |
| 4   | 549   | 137 | 16  | 7.7  | 1,820 |
| 16  | 1,865 | 117 | 26  | 8.7  | 1,927 |
| 32  | 3,420 | 107 | 35  | 9.8  | 2,116 |
| 64  | 6,178 | 97  | 60  | 13.2 | 2,431 |
| 128 | 8,360 | 65  | 144 | 66.7 | 3,716 |

Up to 64 concurrent requests, total output grows almost in line with load. From 64 to 128 it grows only about 35% while the slowest token gaps jump 5x: that's the knee. Full details: [results/](results/h100-80gb_mistral-7b_vllm-0.8.5.md).

## How it works

```
vllm-bench pod (CPU only, same vLLM image)            your vLLM pod (GPU)
benchmark_serving.py  ── HTTP, inside the cluster ──►  Service :8000
sends N requests at a time, times every token          answers and streams tokens
```

The test runs inside the cluster, so network delays from outside don't distort the numbers.

## What you need

- A running vLLM server (OpenAI-compatible API) on Kubernetes or OpenShift, reachable through a Service
- `kubectl` (or `oc`) access to its namespace
- The model's tokenizer files available to the test pod (the simplest way: mount the same model volume)

## Steps

**1. Create the test pod.** Edit the places marked `EDIT` in `k8s/bench-pod.yaml` (image version, model volume, optional API key Secret), then:

```bash
kubectl apply -n <your-namespace> -f k8s/bench-pod.yaml
kubectl get pod vllm-bench -n <your-namespace> -w        # wait for Running, then Ctrl+C
```

**2. vLLM 0.8.5 only: install two packages in the test pod.** The 0.8.5 image doesn't include `pandas` and `datasets`, which the benchmark script needs. Install them without changing any package already in the image:

```bash
kubectl exec -n <your-namespace> vllm-bench -- sh -c "pip freeze | grep -v '@' > /tmp/constraints.txt && pip install --user -c /tmp/constraints.txt pandas datasets"
```

If your cluster reaches the internet through a proxy, add `--proxy http://<proxy-host>:<port>` to the `pip install` part.

**3. Set your values** at the top of `scripts/sweep.sh`: namespace, vLLM Service URL, model name, tokenizer path.

**4. Run the sweep** (about 5 minutes; it puts heavy load on the vLLM server you point it at):

```bash
bash scripts/sweep.sh
# on OpenShift:
KUBECTL=oc bash scripts/sweep.sh
```

It prints a result table after each level, copies the JSON files to `results/raw/`, and ends with a summary table.

## Reading the results

- **TTFT (time to first token):** how long a user waits before the first word appears. Grows with prompt length and with queueing.
- **TPOT / ITL:** the gap between words while the answer streams. TPOT is each request's average; ITL p99 catches the stutters that averages hide.
- **Output tok/s:** total tokens generated per second across all requests: the work done, and the number that drives cost.
- **The knee:** the point where adding load brings little extra output but much slower answers. Your capacity is the highest concurrency that still meets your latency target.

Concurrent requests are not the same as users: real users read and type between messages, so one slot can serve many people.

## Notes

- Tested with vLLM 0.8.5. In newer vLLM versions the same tool is the `vllm bench serve` command, and some option names may differ. Check `vllm bench serve --help`.
- The test uses vLLM's built-in `sonnet` dataset (real text) and `--ignore-eos`, so every answer has the same length and runs are comparable.
- For production-grade benchmarking, the vLLM docs also point to GuideLLM.
- Results depend on GPU, model, vLLM version, server settings and workload. Treat the example above as an illustration, not a guarantee.

## License

MIT. Created by Sagir Pathan.
