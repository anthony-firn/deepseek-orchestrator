"""Optional live check against a running server.

Skipped unless VLLM_ENDPOINT_URL is set, for example after
`terraform output -raw port_forward_command` and `scripts/deploy_model.sh`:

    VLLM_ENDPOINT_URL=http://localhost:8000 pytest tests/integration
"""
import json
import os
import urllib.request

import pytest

ENDPOINT = os.getenv("VLLM_ENDPOINT_URL")
MODEL = os.getenv("SERVED_MODEL_NAME", "deepseek-r1")

pytestmark = pytest.mark.skipif(ENDPOINT is None, reason="VLLM_ENDPOINT_URL not set")


def test_chat_completion():
    body = json.dumps({
        "model": MODEL,
        "messages": [{"role": "user", "content": "What is 2 + 2? Answer with a number."}],
        "max_tokens": 512,
        "temperature": 0.0,
    }).encode()
    request = urllib.request.Request(f"{ENDPOINT.rstrip('/')}/v1/chat/completions", data=body,
                                     headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=120) as response:
        data = json.load(response)
    assert data["choices"][0]["message"]["content"].strip()
