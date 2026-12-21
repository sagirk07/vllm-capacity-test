#!/usr/bin/env bash
# Runs the same test at increasing concurrency (1 -> 128) against your vLLM server,
# saves one JSON result per level, copies them here and prints a summary table.
set -euo pipefail

# ---------- settings: change these to match your setup ----------
NAMESPACE="default"                          # namespace of the vllm-bench pod
POD="vllm-bench"                             # name of the test-client pod
BASE_URL="http://vllm:8000"                  # your vLLM Service, as seen from inside the cluster
MODEL="mistral-7b"                           # the --served-model-name of your vLLM server
TOKENIZER="/models/Mistral-7B-Instruct-v0.3" # model folder inside the pod (for token counting)
INPUT_LEN=500                                # prompt length in tokens (upper limit)
OUTPUT_LEN=250                               # answer length in tokens
LEVELS="1:20 4:40 16:100 32:200 64:300 128:500"   # concurrency:number_of_prompts
OUT_DIR="results/raw"                        # local folder for the JSON results
KUBECTL="${KUBECTL:-kubectl}"                # on OpenShift run:  KUBECTL=oc bash scripts/sweep.sh
# -----------------------------------------------------------------

BENCH=/vllm-workspace/benchmarks             # where the vLLM image keeps its benchmark scripts

"$KUBECTL" -n "$NAMESPACE" exec "$POD" -- mkdir -p /tmp/results

for level in $LEVELS; do
  c="${level%%:*}"
  n="${level##*:}"
  file=$(printf "c%03d.json" "$c")
  echo "=== ${c} concurrent requests (${n} prompts) ==="
  "$KUBECTL" -n "$NAMESPACE" exec "$POD" -- python3 "$BENCH/benchmark_serving.py" \
    --backend vllm \
    --base-url "$BASE_URL" \
    --model "$MODEL" \
    --tokenizer "$TOKENIZER" \
    --dataset-name sonnet \
    --dataset-path "$BENCH/sonnet.txt" \
    --sonnet-input-len "$INPUT_LEN" \
    --sonnet-output-len "$OUTPUT_LEN" \
    --sonnet-prefix-len 0 \
    --ignore-eos \
    --max-concurrency "$c" \
    --num-prompts "$n" \
    --percentile-metrics ttft,tpot,itl,e2el \
    --metric-percentiles 50,95,99 \
    --save-result \
    --result-dir /tmp/results \
    --result-filename "$file"
done

# Copy all results to this machine
mkdir -p "$OUT_DIR"
"$KUBECTL" -n "$NAMESPACE" exec "$POD" -- tar cf - -C /tmp/results . | tar xf - -C "$OUT_DIR"
echo "Results copied to $OUT_DIR"

# Print the summary (runs inside the pod, so you don't need Python locally)
"$KUBECTL" -n "$NAMESPACE" exec -i "$POD" -- python3 - /tmp/results < "$(dirname "$0")/summarize.py"
