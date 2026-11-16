"""idle_shutdown.sh stops the instance only after IDLE_MINUTES without vLLM requests."""
import os
import subprocess
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[2] / "scripts" / "idle_shutdown.sh"

BUSY = """# HELP vllm:num_requests_running Number of requests currently running.
vllm:num_requests_running{model_name="deepseek-r1"} 1.0
vllm:num_requests_waiting{model_name="deepseek-r1"} 0.0
"""
IDLE = BUSY.replace("running{model_name=\"deepseek-r1\"} 1.0", "running{model_name=\"deepseek-r1\"} 0.0")
WAITING = IDLE.replace("waiting{model_name=\"deepseek-r1\"} 0.0", "waiting{model_name=\"deepseek-r1\"} 3.0")


class Instance:
    def __init__(self, tmp_path):
        self.dir = tmp_path
        self.metrics = tmp_path / "metrics"
        self.state = tmp_path / "state"
        self.keepalive = tmp_path / "keepalive"
        self.stopped = tmp_path / "stopped"

    def tick(self, now, metrics=None, idle_minutes=30):
        if metrics is None:
            self.metrics.unlink(missing_ok=True)
        else:
            self.metrics.write_text(metrics)
        env = {
            "PATH": os.environ["PATH"],
            "METRICS_URL": self.metrics.as_uri(),
            "STATE_FILE": str(self.state),
            "KEEPALIVE_FILE": str(self.keepalive),
            "SHUTDOWN": f"touch {self.stopped}",
            "IDLE_MINUTES": str(idle_minutes),
            "NOW": str(now),
        }
        result = subprocess.run(["bash", str(SCRIPT)], env=env, capture_output=True, text=True)
        assert result.returncode == 0, result.stderr
        return self.stopped.exists()


def test_first_run_starts_the_clock_instead_of_stopping(tmp_path):
    node = Instance(tmp_path)
    assert not node.tick(10_000, IDLE)
    assert node.state.read_text().strip() == "10000"


def test_stops_after_the_idle_period(tmp_path):
    node = Instance(tmp_path)
    node.tick(0, IDLE)
    assert not node.tick(29 * 60, IDLE)
    assert node.tick(30 * 60, IDLE)


def test_running_or_waiting_requests_reset_the_clock(tmp_path):
    node = Instance(tmp_path)
    node.tick(0, IDLE)
    assert not node.tick(25 * 60, BUSY)
    assert not node.tick(50 * 60, WAITING)
    assert not node.tick(79 * 60, IDLE)
    assert node.tick(80 * 60, IDLE)


def test_an_unreachable_server_counts_as_idle(tmp_path):
    node = Instance(tmp_path)
    node.tick(0, IDLE)
    assert node.tick(31 * 60, None)


def test_keepalive_file_holds_the_instance_up(tmp_path):
    node = Instance(tmp_path)
    node.tick(0, IDLE)
    node.keepalive.touch()
    assert not node.tick(120 * 60, None)
    node.keepalive.unlink()
    assert not node.tick(121 * 60, None)
    assert node.tick(151 * 60, None)
