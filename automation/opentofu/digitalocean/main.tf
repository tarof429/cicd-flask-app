data "digitalocean_ssh_key" "terraform" {
  name = "taro"
}

resource "digitalocean_droplet" "web" {
  name   = "test-droplet"
  region = "sfo2"
  size   = "s-1vcpu-1gb"
  image  = "ubuntu-24-04-x64"

  ssh_keys = [
    data.digitalocean_ssh_key.terraform.id
  ]
}

output "droplet_ip" {
  value = digitalocean_droplet.web.ipv4_address
}