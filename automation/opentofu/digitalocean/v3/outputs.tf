output "droplet_ip" {
  value       = digitalocean_droplet.web.ipv4_address
  description = "Public IP of droplet"
}