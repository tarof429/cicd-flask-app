terraform {
  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "~> 2.0"
    }
  }
}

provider "digitalocean" {
  token = var.do_token
}

data "http" "my_public_ip" {
  url                = "https://icanhazip.com"
  request_timeout_ms = 5000
}

locals {
  my_public_ip = chomp(data.http.my_public_ip.response_body)
}

data "digitalocean_ssh_key" "terraform" {
  name = "taro"
}

resource "digitalocean_droplet" "web" {
  name   = "test-droplet"
  region = "sfo2"
  size   = var.droplet_size
  image  = "ubuntu-24-04-x64"

  ssh_keys = [
    data.digitalocean_ssh_key.terraform.id
  ]
}

resource "digitalocean_firewall" "web" {
  name = "web-firewall"

  droplet_ids = [digitalocean_droplet.web.id]

  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = ["${local.my_public_ip}/32"]
  }

  outbound_rule {
    protocol              = "tcp"
    port_range            = "0"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "udp"
    port_range            = "0"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "icmp"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }
}