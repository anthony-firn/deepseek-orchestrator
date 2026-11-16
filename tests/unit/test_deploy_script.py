"""deploy_model.sh builds the right `vllm serve` command without needing a GPU."""
import os
import shlex
import stat
import subprocess
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[2] / "scripts" / "deploy_model.sh"


def run(env=None, args=(), path_dir=None):
    full = {"PATH": os.environ["PATH"], "DRY_RUN": "1", **(env or {})}
    if path_dir:
        full["PATH"] = f"{path_dir}:{full['PATH']}"
    return subprocess.run(["bash", str(SCRIPT), *args], env=full, capture_output=True, text=True)


def command(result):
    assert result.returncode == 0, result.stderr
    return shlex.split(result.stdout)


def fake_nvidia_smi(tmp_path, gpus):
    tool = tmp_path / "nvidia-smi"
    lines = "".join(f'echo "GPU {i}: NVIDIA A10G (UUID: GPU-{i})"\n' for i in range(gpus))
    tool.write_text("#!/usr/bin/env bash\n" + lines)
    tool.chmod(tool.stat().st_mode | stat.S_IEXEC)
    return tmp_path


def test_defaults_serve_the_7b_distilled_model_privately():
    cmd = command(run({"TENSOR_PARALLEL": "1"}))
    assert cmd[:3] == ["vllm", "serve", "deepseek-ai/DeepSeek-R1-Distill-Qwen-7B"]
    assert cmd[cmd.index("--host") + 1] == "127.0.0.1"
    assert cmd[cmd.index("--port") + 1] == "8000"
    assert cmd[cmd.index("--served-model-name") + 1] == "deepseek-r1"
    assert cmd[cmd.index("--max-model-len") + 1] == "16384"


def test_tensor_parallel_defaults_to_every_listed_gpu(tmp_path):
    cmd = command(run(path_dir=fake_nvidia_smi(tmp_path, 4)))
    assert cmd[cmd.index("--tensor-parallel-size") + 1] == "4"


def test_settings_and_extra_arguments_pass_through():
    cmd = command(run({"TENSOR_PARALLEL": "2", "MODEL": "/models/my checkpoint", "PORT": "9000"},
                      args=["--enable-prefix-caching"]))
    assert cmd[2] == "/models/my checkpoint"
    assert cmd[cmd.index("--port") + 1] == "9000"
    assert cmd[-1] == "--enable-prefix-caching"


def test_refuses_to_guess_without_gpus(tmp_path):
    result = run(path_dir=fake_nvidia_smi(tmp_path, 0))
    assert result.returncode == 2
    assert "TENSOR_PARALLEL" in result.stderr


def test_rejects_a_bad_gpu_count():
    result = run({"TENSOR_PARALLEL": "two"})
    assert result.returncode == 2
