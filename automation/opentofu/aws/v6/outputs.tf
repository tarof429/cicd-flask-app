output "instance_ip" {
  value       = aws_instance.web.public_ip
  description = "Public IP of instance"
}

output "ssh_command" {
  value = "ssh -i ${var.key_name}.pem ubuntu@${aws_instance.web.public_ip}"
}