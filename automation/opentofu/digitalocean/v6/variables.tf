variable "do_token" {
  description = "DigitalOcean API token"
  type        = string
  sensitive   = true
}

variable "droplet_size" {
  description = "Droplet size"
  type        = string
}

variable "region" {
}

variable "db_size" {}