# # Opentofu with AWS

## Introduction

After successfully mastering some basics on how to create cloud infrastructure in Digitalocean with Opentofu, I wondered how much of this knowledge would carry over to AWS. I wasn't sure whether it's similar, more complicated, or about the same. Most courses that I've taken on Terraform create VPCs in AWS, but I feel that this is part of my confusion and frustration. In ny continuing exploration of using Opentofu, I intend to focus on creating infrastructure that allows me to deploy my application to AWS. 

## Authentication

The first hurdle is figuring out which authentication mechanism to use. Below is a table describing three approaches.

| Method | What it does | Security considerations |
|---|---|---|
| `aws configure` | Stores long-lived access keys in `~/.aws/credentials`. | Convenient, but requires managing permanent credentials. |
| Environment variables | Supplies access keys to processes through variables such as `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`. | Can be exposed through shell history, process environments, logs, or scripts. |
| `aws login` | Authenticates through a browser and obtains temporary AWS credentials. | Avoids permanent access keys, but cached credentials and tokens are still sensitive. |

Since I already know about `aws configure` and using environment variables, I will focus on using `aws login`. This method does not use access keys and provides temporary credentials that are valid for 12 hours. But since temporary credentials make sense when using opentofu and not when using the CLI normally, I investigated in using profiles.

### Creating profile

To create a profile, edit ~/.aws/config and add a profile called `opentofu`:

```sh
[default]
region = us-west-2
output = json

[profile opentofu]
region = us-west-2
output = json
```

To list profiles:

```sh
 aws configure list-profiles
default
opentofu
```

To list the default profile:

```sh
aws configure list
NAME       : VALUE                    : TYPE             : LOCATION
profile    : <not set>                : None             : None
access_key : redacted                 : shared-credentials-file : 
secret_key : redacted                 : shared-credentials-file : 
region     : us-west-2                : config-file      : ~/.aws/config
```

To list the opentofu profile:

```sh
aws configure list --profile opentofu
$ aws configure list --profile opentofu
NAME       : VALUE                    : TYPE             : LOCATION
profile    : opentofu                 : manual           : --profile
access_key : <not set>                : None             : None
secret_key : <not set>                : None             : None
region     : us-west-2                : config-file      : ~/.aws/config
```

### Logging In

Now I can login using the profile.

```sh
aws login --profile opentofu --remote
```

Afterwards, I can view our assumed identity.

```sh
aws sts get-caller-identity --profile opentofu
{
    "UserId": "redacted",
    "Account": "redacted",
    "Arn": "redacted"
}
```

Afterwards, I can run aws commands.

```sh
$ aws s3 ls
redacted
```

But note that authentication using temporary credentials does not restrict what we can do. 

## v1: Create role

What we can is create a role. In the AWS Console, create a role named `Opentofu` and give it `EC2FullAcess` permissions. In `main.tf`, we can assume this role.

```sh
  assume_role {
    role_arn = "redacted"
  }
```

But this role mereley grants permissions, it does not deny actions. We then need to create a custom policy called `DenyVPCPolicy` like the following and attach it to the role.

```sh
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Statement1",
      "Effect": "Deny",
      "Action": [
        "ec2:CreateVpc",
        "ec2:DeleteVpc",
        "ec2:CreateDefaultVpc"
      ],
      "Resource": "*"
    }
  ]
}
```

I created this using the Policy Generator at https://awspolicygen.s3.amazonaws.com/policygen.html.

If we try to create a VPC using Opentofu then we should get an error like:

```sh
│ Error: creating EC2 VPC: operation error EC2: CreateVpc, https response error StatusCode: 403
```

## v2: Create instance

Satisfied with this exercise, in v2 I create an EC2 instance. However, I was not able to SSH to the instance. To fix this, we need to associate an SSH key with the instance and specify the security group that allows inbound port 22.

Thus far, AWS roles and policies are more permissive than restrictive, while actual access to the instance is more secure by default. In contrast, Digitalocean policies are flat and access is permissive by default.

# v3: Configure security group and key name

In this version, I configure the EC2 instance with an existing security group and key name. This allowed me to SSH to the instance.n This is usually enough for a simple test; however, ideally I'd create the security group to have better control over the ports.

Since the instance is launched in a default subnetthat has *Auto-assign public IPv4 address* set to true, the instance will automatically obtain a pubic IP address. Otherwise, we need to set *associate_public_ip_address* in main.tf.

# v4: Create VPC

In this version, I wanted to create my own VPC with a public and private subnet. The public subnet is associated with an Internet Gateway but the private subnet can only be routed to itself.

Since my role has a policy that denies the creation of VPCs, I've tweaked my policy to the following:

```sh
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Statement1",
      "Effect": "Deny",
      "Action": [
        "ec2:CreateDefaultVpc",
        "ec2:CreateDefaultSubnet"
      ],
      "Resource": "*"
    }
  ]
}
```

# v5: Launch instance in VPC

In v5, I launch an instance in my VPC and add a security group with some rules. To test, once logged into the instance run a web server using Python and use curl to test it. The instance also has a public DNS so that can be used to test the endpoints.

For example, from the instance:

```sh
python3 -m http.server 5000
```

Then from a separate window, run (locally):

```sh
% curl http://redacted:5000
<!DOCTYPE HTML>
<html lang="en">
<head>
<meta charset="utf-8">
<style type="text/css">
:root {
color-scheme: light dark;
}
</style>
<title>Directory listing for /</title>
</head>
<body>
<h1>Directory listing for /</h1>
<hr>
<ul>
<li><a href=".bash_history">.bash_history</a></li>
<li><a href=".bash_logout">.bash_logout</a></li>
<li><a href=".bashrc">.bashrc</a></li>
<li><a href=".cache/">.cache/</a></li>
<li><a href=".profile">.profile</a></li>
<li><a href=".ssh/">.ssh/</a></li>
</ul>
<hr>
</body>
</html>
```

# v6 Create RDS

In oder to create an RDS, the OpenTofu role needs a policy such as the AmazonRDSFullAcess policy to allow the creation of RDS databases. I've creaeted a policy called `RDSAcess` with the following permissions.

```sh
{
	"Version": "2012-10-17",
	"Statement": [
		{
			"Sid": "VisualEditor0",
			"Effect": "Allow",
			"Action": "rds:*",
			"Resource": "*"
		}
	]
}
```

Database connectivity from the EC2 instance can be tested using the *db-connect* client located in the python directory. Since the security group restricts database connections to the Ec2 instance only, this client needs to be run from the EC2 instance.

Note that the key used for the EC2 instance needs to match the key that will be used in the Jenkins pipeline. Therefore, in order for the pipeline to deploy the app to the instance,  upload the public key of the Jenkins server to AWS, call it *jenkins-server-key*, and use that key name when creating the EC2 instance in the plan.

A note about the public IP of the EC2 instance. Although the instance is assigned a CIDR block for the public subnet, that IP is mapped to the public IP assigned to the Internet Gateway. In other words, the public IP is still managed by AWS.

For RDS, in addition to being encrypted at rest, communication with the EC2 instance is also encrypted. This can be confirmed using AWS Config.

<img src="images/aws_config_rds.png" />

I haven't used AWS Config before this, so I experimented with adding another rule: *rds_logging_enabled* to see what would happen. Surprisingly, my database is non-compliant even though I can see Cloudwatch logs for the database.

<img src="images/aws_config_rds_concompliant.png" />

I then modified database settings for the database and manually selected PostgreSQL log exports.

<img src="images/aws_config_rds_concompliant.png" />

However, after re-evaluating the rule it still fails. I tried enablign all log eports and the status didn't change. This area is out of scope of my exploration of Opentofu.