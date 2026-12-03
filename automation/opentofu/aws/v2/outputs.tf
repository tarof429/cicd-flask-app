output "instance_ip" {
  value       = aws_instance.web.public_ip
  description = "Public IP of instance"
}