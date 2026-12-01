variable "do_token" {
  description = "DigitalOcean API token"
  type        = string
  sensitive   = true
}

variable "droplet_size" {
  description = "Droplet size"
  type        = string
}

variable "my_ip" {
  description = "My public IP"
  type        = string
}