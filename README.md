[![CI](https://github.com/anthony-firn/deepseek-orchestrator/actions/workflows/test.yml/badge.svg)](https://github.com/anthony-firn/deepseek-orchestrator/actions/workflows/test.yml)

# DeepSeek Orchestrator

Run a DeepSeek-R1 distilled model on your own AWS GPU instance with [vLLM](https://docs.vllm.ai/), reach it
privately, and stop paying for the GPU when nobody is using it.

- **Terraform** creates one GPU instance on the AWS Deep Learning AMI in its own VPC. No ports are open by
  default: you connect through AWS Session Manager, including port forwarding to the API. IMDSv2 is required
  and the root volume is encrypted.
- **`scripts/deploy_model.sh`** starts vLLM's OpenAI-compatible server for any Hugging Face model ID or local
  path, sharded across every GPU on the machine.
- **`scripts/idle_shutdown.sh`** stops the instance after 30 minutes without requests, using vLLM's own
  request metrics. The disk and downloaded weights stay, so starting it again is quick.

## Status

The Terraform is formatted and validated, and the scripts are shellchecked and unit-tested in CI with stand-ins
for the GPU and the vLLM metrics endpoint. A full deployment on AWS is not part of CI; run the optional live
test below against your own instance.

An earlier version of this repository also sketched fine-tuning the full 671B model and distilling it into
smaller ones. Those scripts were never run, depended on code outside the repository, and fine-tuning a 671B
model needs a multi-node cluster rather than one instance, so they were removed.

## Use it

You need Terraform 1.4+, the AWS CLI with the
[Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html),
and GPU quota for the instance type in your account.

```bash
cd terraform
cp example.tfvars terraform.tfvars        # optional: region, instance type, tags
terraform init
terraform apply
$(terraform output -raw session_command)  # a shell on the instance
```

On the instance:

```bash
git clone https://github.com/anthony-firn/deepseek-orchestrator /opt/deepseek-orchestrator
cd /opt/deepseek-orchestrator
python3 -m venv ~/vllm && . ~/vllm/bin/activate && pip install vllm
./scripts/deploy_model.sh                                            # DeepSeek-R1-Distill-Qwen-7B
echo '* * * * * /opt/deepseek-orchestrator/scripts/idle_shutdown.sh' | sudo crontab -
```

From your computer, forward the API and call it:

```bash
$(terraform -chdir=terraform output -raw port_forward_command)
curl http://localhost:8000/v1/chat/completions -H 'Content-Type: application/json' \
  -d '{"model": "deepseek-r1", "messages": [{"role": "user", "content": "Why is the sky blue?"}]}'
```

`terraform destroy` removes everything when you are done.

### Choosing a model and instance

| Model | Instance | GPUs |
| --- | --- | --- |
| `deepseek-ai/DeepSeek-R1-Distill-Qwen-7B` (default), `-Llama-8B` | `g5.2xlarge` (default) | 1x A10G, 24 GB |
| `deepseek-ai/DeepSeek-R1-Distill-Qwen-14B`, `-Qwen-32B` | `g5.12xlarge` | 4x A10G, 96 GB |

Set `MODEL` and the Terraform `instance_type` to match. The full 671B DeepSeek-R1 does not fit on these
instances. If `terraform plan` cannot find an AMI, list the current Deep Learning AMI names with
`aws ec2 describe-images --owners amazon --filters 'Name=name,Values=Deep Learning*Ubuntu 22.04*'` and set
`ami_name_filter`.

### Script settings

| Variable | Default | |
| --- | --- | --- |
| `MODEL` | `deepseek-ai/DeepSeek-R1-Distill-Qwen-7B` | Hugging Face ID or local path |
| `SERVED_MODEL_NAME` | `deepseek-r1` | the `model` value clients send |
| `HOST`, `PORT` | `127.0.0.1`, `8000` | keep `127.0.0.1` when using port forwarding |
| `TENSOR_PARALLEL` | every GPU `nvidia-smi` lists | |
| `MAX_MODEL_LEN` | `16384` | lower it if the model does not fit |
| `IDLE_MINUTES` | `30` | for `idle_shutdown.sh` |

Arguments after `deploy_model.sh` go straight to `vllm serve`. While `/var/tmp/deepseek-keepalive` exists,
`idle_shutdown.sh` leaves the instance running; an unreachable server counts as idle, so a crashed server does
not keep the GPU billed.

## Tests

```bash
pip install -r requirements-dev.txt
pytest                                                 # scripts, plus Terraform fmt/validate if installed
VLLM_ENDPOINT_URL=http://localhost:8000 pytest tests/integration   # against a running server
```

## License

MIT. See [LICENSE](LICENSE). DeepSeek is a trademark of its owners; this project is not affiliated with them.
