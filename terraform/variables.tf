variable "project" {
  description = "Prefix for resource names and the Project tag."
  type        = string
  default     = "deepseek-orchestrator"
}

variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "extra_tags" {
  description = "Extra tags applied to every resource, such as owner or cost center."
  type        = map(string)
  default     = {}
}

# Network

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr" {
  description = "CIDR block for the public subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "ssh_ingress_cidrs" {
  description = "CIDR blocks allowed to SSH in. Empty (the default) opens no SSH port; use Session Manager instead."
  type        = list(string)
  default     = []
}

variable "inference_ingress_cidrs" {
  description = "CIDR blocks allowed to reach the vLLM API directly. Empty (the default) keeps it private; use Session Manager port forwarding."
  type        = list(string)
  default     = []
}

variable "inference_port" {
  description = "Port the vLLM server listens on."
  type        = number
  default     = 8000
}

# Instance

variable "instance_type" {
  description = "GPU instance type. g5.2xlarge (one 24 GB A10G) serves the 7B and 8B distilled models; use g5.12xlarge (4x A10G) for 14B and 32B."
  type        = string
  default     = "g5.2xlarge"
}

variable "root_volume_gb" {
  description = "Root volume size in GiB; model weights are downloaded here."
  type        = number
  default     = 200
}

variable "key_pair_name" {
  description = "Optional existing EC2 key pair for SSH. Leave null to use Session Manager only."
  type        = string
  default     = null
}

variable "ami_name_filter" {
  description = "Name filter for the AWS Deep Learning AMI."
  type        = string
  default     = "Deep Learning OSS Nvidia Driver AMI GPU PyTorch * (Ubuntu 22.04) *"
}
