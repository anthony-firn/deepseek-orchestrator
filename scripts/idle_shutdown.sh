#!/usr/bin/env bash
# Stop this instance once the vLLM server has had no requests for IDLE_MINUTES.
# Run it every minute, for example from root's crontab:
#
#   * * * * * /opt/deepseek-orchestrator/scripts/idle_shutdown.sh >> /var/log/idle-shutdown.log 2>&1
#
# A request counts as activity while vLLM reports it running or waiting. If the server
# cannot be reached, that minute counts as idle, so a crashed server does not keep a GPU
# billed. To keep the instance up while working without vLLM, create KEEPALIVE_FILE.
# The Terraform sets shutdown behavior to "stop": the disk and downloaded weights remain.
#
# Environment (all optional):
#   METRICS_URL     vLLM Prometheus endpoint (default: http://127.0.0.1:8000/metrics)
#   IDLE_MINUTES    minutes without requests before stopping (default: 30)
#   STATE_FILE      holds the last time the server was busy (default: /var/tmp/deepseek-idle)
#   KEEPALIVE_FILE  while this file exists the instance stays up (default: /var/tmp/deepseek-keepalive)
#   SHUTDOWN        command that stops the instance (default: shutdown -h now)
#   NOW             current Unix time, for tests
set -euo pipefail

METRICS_URL=${METRICS_URL:-http://127.0.0.1:8000/metrics}
IDLE_MINUTES=${IDLE_MINUTES:-30}
STATE_FILE=${STATE_FILE:-/var/tmp/deepseek-idle}
KEEPALIVE_FILE=${KEEPALIVE_FILE:-/var/tmp/deepseek-keepalive}
SHUTDOWN=${SHUTDOWN:-"shutdown -h now"}
now=${NOW:-$(date +%s)}

if ! [[ "$IDLE_MINUTES" =~ ^[0-9]+$ ]]; then
  echo "IDLE_MINUTES must be a whole number of minutes, got '$IDLE_MINUTES'." >&2
  exit 2
fi

busy=0
if [[ -e "$KEEPALIVE_FILE" ]]; then
  busy=1
elif metrics=$(curl -fsS --max-time 5 "$METRICS_URL" 2>/dev/null); then
  # Sum running and waiting requests across every served model.
  busy=$(awk '/^vllm:num_requests_(running|waiting)[{ ]/ { sum += $NF } END { print (sum > 0) ? 1 : 0 }' <<<"$metrics")
fi

last=""
[[ -f "$STATE_FILE" ]] && last=$(<"$STATE_FILE")
if [[ "$busy" == 1 || ! "$last" =~ ^[0-9]+$ ]]; then
  # Busy now, or the first run after boot: start the idle clock here.
  echo "$now" >"$STATE_FILE"
  exit 0
fi

idle=$((now - last))
if ((idle >= IDLE_MINUTES * 60)); then
  echo "$(date -u +%FT%TZ -d "@$now" 2>/dev/null || echo "$now") idle for $((idle / 60)) minutes; stopping"
  rm -f "$STATE_FILE"
  bash -c "$SHUTDOWN"
fi
