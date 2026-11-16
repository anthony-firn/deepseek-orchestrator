output "gpu_instance_id" {
  description = "EC2 instance ID of the GPU node."
  value       = aws_instance.gpu.id
}

output "gpu_instance_type" {
  description = "Instance type of the GPU node."
  value       = aws_instance.gpu.instance_type
}

output "gpu_public_ip" {
  description = "Public IPv4 address (reachable only from the CIDRs you allowed)."
  value       = aws_instance.gpu.public_ip
}

output "session_command" {
  description = "Open a shell on the instance through Session Manager."
  value       = "aws ssm start-session --region ${var.aws_region} --target ${aws_instance.gpu.id}"
}

output "port_forward_command" {
  description = "Forward the vLLM API to localhost through Session Manager."
  value       = "aws ssm start-session --region ${var.aws_region} --target ${aws_instance.gpu.id} --document-name AWS-StartPortForwardingSession --parameters portNumber=${var.inference_port},localPortNumber=${var.inference_port}"
}

output "security_group_id" {
  description = "Security group of the GPU node."
  value       = aws_security_group.instance_sg.id
}
