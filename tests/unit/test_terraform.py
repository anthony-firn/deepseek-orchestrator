"""The Terraform is formatted and valid. Needs the terraform CLI and network access for `init`."""
import shutil
import subprocess
from pathlib import Path

import pytest

TERRAFORM = Path(__file__).resolve().parents[2] / "terraform"

pytestmark = pytest.mark.skipif(shutil.which("terraform") is None, reason="terraform CLI not installed")


def tf(*args):
    return subprocess.run(["terraform", f"-chdir={TERRAFORM}", *args], capture_output=True, text=True)


def test_formatted():
    result = tf("fmt", "-check", "-recursive")
    assert result.returncode == 0, "run `terraform fmt -recursive`: " + result.stdout


def test_valid():
    init = tf("init", "-backend=false", "-input=false", "-no-color")
    assert init.returncode == 0, init.stderr
    result = tf("validate", "-no-color")
    assert result.returncode == 0, result.stderr + result.stdout
