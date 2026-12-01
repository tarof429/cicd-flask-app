# Opentofu with Digitalocean

## Pre-requisites

Create a Digitalocean token with the following custom scopes:

| Resource | Permission | Purpose |
|---|---|---|
| Droplet | `droplet:read` | Read existing Droplets |
| Droplet | `droplet:create` | Create Droplets |
| Droplet | `droplet:update` | Update Droplets |
| Droplet | `droplet:delete` | Destroy Droplets |
| SSH Key | `ssh_key:read` | Retrieve existing SSH keys |
| Region | `regions:read` | List available regions |
| Size | `sizes:read` | List available Droplet sizes |
| Image | `image:read` | Retrieve available OS images |
| Snapshot | `snapshot:read` | Retrieve available snapshots |
| Action | `actions:read` | Inspect resource operations |
| VPC | `vpc:read` | Retrieve available VPCs |
| Firewall | `firewall:create` | Create firewall |
| Firewall | `firewall:read` | Retrieve firewall |
| Firewall | `firewall:update` | Update firewall |
| Firewall | `firewall:delete` | Delete firewall |
| Tag | `tag:create` | Create tag |
| Tag | `tag:read` | Read existing tags |
| Tag | `tag:delete` | Delete tag |
| Database | `database:create` | Create database |
| Database | `database:read` | Read existing databases |
| Database | `database:update` | Update database |
| Database | `database:delete` | Delete database |

Save the token to a file.

## Usage

### v1: Our first version

The first version introduces tofu by creating a droplet. The module structure follows best practices as described at https://developer.hashicorp.com/terraform/language/modules/develop/structure. Tofu does not mandate any particular structure, and for a very small project everything can be written in main.tf.

The first step is to initialize the project.

```sh
tofu init
```

Next, run `tofu plan`. Opentofu will prompt for variable values.

```sh
$ tofu plan
var.do_token
  Enter a value: redacted

data.digitalocean_ssh_key.terraform: Reading...
data.digitalocean_ssh_key.terraform: Read complete after 0s [name=taro]

No changes. Your infrastructure matches the configuration.
```

Run `tofu apply` to apply the plan.

```sh
$ tofu apply
var.do_token
  DigitalOcean API token

  Enter a value: 

data.digitalocean_ssh_key.terraform: Reading...
data.digitalocean_ssh_key.terraform: Read complete after 0s [name=taro]

OpenTofu used the selected providers to generate the following execution plan. Resource actions are indicated with the following symbols:
  + create

OpenTofu will perform the following actions:

  # digitalocean_droplet.web will be created
  + resource "digitalocean_droplet" "web" {
      + backups              = false
      + created_at           = (known after apply)
      + disk                 = (known after apply)
      + graceful_shutdown    = false
      + id                   = (known after apply)
      + image                = "ubuntu-24-04-x64"
      + ipv4_address         = (known after apply)
      + ipv4_address_private = (known after apply)
      + ipv6                 = false
      + ipv6_address         = (known after apply)
      + locked               = (known after apply)
      + memory               = (known after apply)
      + monitoring           = false
      + name                 = "test-droplet"
      + price_hourly         = (known after apply)
      + price_monthly        = (known after apply)
      + private_networking   = (known after apply)
      + public_networking    = (known after apply)
      + region               = "sfo2"
      + resize_disk          = true
      + size                 = "s-1vcpu-1gb"
      + ssh_keys             = [
          + "45062435",
        ]
      + status               = (known after apply)
      + urn                  = (known after apply)
      + vcpus                = (known after apply)
      + volume_ids           = (known after apply)
      + vpc_uuid             = (known after apply)
    }

Plan: 1 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + droplet_ip = (known after apply)

Do you want to perform these actions?
  OpenTofu will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes

digitalocean_droplet.web: Creating...
digitalocean_droplet.web: Still creating... [10s elapsed]
digitalocean_droplet.web: Still creating... [20s elapsed]
digitalocean_droplet.web: Still creating... [30s elapsed]
digitalocean_droplet.web: Creation complete after 33s [id=624976404]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.

Outputs:

droplet_ip = "redacted"
```

Destroy the droplet by running `tofu destroy`.

### v2: Attach a basic firewall to a droplet

The droplet in v1 did not have a firewall. The firewall in v2 aims to restrict access, albiet in a limited fashion. To summarize, the firewall:

- Allows inbound SSH access
- Allows package updates using TCP and any port
- Allows DNS lookups using outbound port 53
- Allows ICMP ping to public websites

The improvements are minor. When I create a firewall manually, I limit the inbound port *and* IP, but in this version I don't know how to do that yet.

### v3: Use terraform.tfvars to define variables

In this version, I start to use a file called *terraform.tfvars* to define variables including our API token, droplet size, and our public IP. This file is not committed to git; therefore, it's an ideal place to define variables that need to be kept private. 

The format of terraform.tfvars is:

```sh
key = value
```

To have tofu prompt us again, simply remove the defintions in terraform.tfvars.

### v4: Better firewall rules

In v4, the firewall rules are more dynamic and easier to maintain. The source IP is discovered at runtime so we no longer need to specify it in terraform.tfvars.

### v5: Create PostgresSQL cluster

In v5, I just create a PostgresSQL cluster. The best documentation I could find on how to do this is at https://search.opentofu.org/provider/opentofu/digitalocean/v2.68.0/docs/resources/database_cluster. Out of curiosity, I also print some values from the database. Apparently Opentofu does not want you to print passwords so that has been excluded. Overall, I find that printing database values is not very useful since you can just get it from the UI. They are also stored locally in terraform.tfstate.

## v6: Connecting the droplet to the database

In v6, I create a firewall for the database and restrict access to the droplet; this is documented at https://search.opentofu.org/provider/opentofu/digitalocean/v2.68.0/docs/resources/database_firewall.

Since database creation is normally a time-consuming process, I was worried that the entire process would take a long time if the resources were created syncrhonously. However, from the tofu output I do see that some droplet, database and firewall are created concurrently, and then tofu just waits for the database creation to finish.

I actually configured the droplet using Ansible and deployed the Flask web application using Jenkins. Firewall rules were subsequently modified to allow me to access port 5000 and 8025.