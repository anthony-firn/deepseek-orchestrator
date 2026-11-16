#!/usr/bin/env bash
# Serve a model with vLLM's OpenAI-compatible server.
#
#   ./scripts/deploy_model.sh
#   MODEL=deepseek-ai/DeepSeek-R1-Distill-Llama-8B ./scripts/deploy_model.sh --enable-prefix-caching
#
# Environment (all optional):
#   MODEL              Hugging Face model ID or local path (default: deepseek-ai/DeepSeek-R1-Distill-Qwen-7B)
#   SERVED_MODEL_NAME  name clients send in the "model" field (default: deepseek-r1)
#   HOST, PORT         bind address (default: 127.0.0.1:8000; reach it through port forwarding)
#   TENSOR_PARALLEL    GPUs to shard the model across (default: every GPU nvidia-smi lists)
#   MAX_MODEL_LEN      maximum context length (default: 16384)
#   VLLM               vLLM command (default: vllm)
#   DRY_RUN=1          print the command instead of running it
# Arguments after the script name are passed to `vllm serve` unchanged.
set -euo pipefail

MODEL=${MODEL:-deepseek-ai/DeepSeek-R1-Distill-Qwen-7B}
SERVED_MODEL_NAME=${SERVED_MODEL_NAME:-deepseek-r1}
HOST=${HOST:-127.0.0.1}
PORT=${PORT:-8000}
MAX_MODEL_LEN=${MAX_MODEL_LEN:-16384}
VLLM=${VLLM:-vllm}

if [[ -z "${TENSOR_PARALLEL:-}" ]]; then
  if ! command -v nvidia-smi >/dev/null 2>&1; then
    echo "nvidia-smi not found; set TENSOR_PARALLEL to the number of GPUs to use." >&2
    exit 2
  fi
  TENSOR_PARALLEL=$(nvidia-smi --list-gpus 2>/dev/null | grep -c '^GPU ' || true)
fi
if ! [[ "$TENSOR_PARALLEL" =~ ^[1-9][0-9]*$ ]]; then
  echo "TENSOR_PARALLEL must be a positive number of GPUs, got '$TENSOR_PARALLEL'." >&2
  exit 2
fi

cmd=("$VLLM" serve "$MODEL"
  --host "$HOST"
  --port "$PORT"
  --served-model-name "$SERVED_MODEL_NAME"
  --tensor-parallel-size "$TENSOR_PARALLEL"
  --max-model-len "$MAX_MODEL_LEN"
  "$@")

if [[ "${DRY_RUN:-0}" == 1 ]]; then
  printf '%q ' "${cmd[@]}"
  echo
  exit 0
fi
exec "${cmd[@]}"
