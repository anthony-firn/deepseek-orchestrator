# Copy to terraform.tfvars and adjust. Everything here is optional.
aws_region    = "us-east-1"
instance_type = "g5.2xlarge" # g5.12xlarge for the 14B and 32B distilled models

# Leave these empty to reach the instance only through Session Manager.
ssh_ingress_cidrs       = []
inference_ingress_cidrs = []

extra_tags = {
  Owner = "you"
}
