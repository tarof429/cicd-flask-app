# Ansible

## Introduction

Often servers needs to be configured after installation. This includes tasks like installing packages, creating or configuration files, and starting and stopping services. Ansible is a great tool to automate this. All tasks can be written using YAML instead of shell scripting providing consistent coding syntax for all users. Ansible scales very well and can configure servers concurrently. It can also perform tasks based on user-defined states and perform loops. 

On the other hand, Ansible is not perfect. Hosts are defined in either INI or YAML and I think INI can be too simplistic for large scenarios while YAML can be too verbose. Some people who aren't familiar with Ansible may bear an inherit distrust of it because it can become quite complicated and difficult to troubleshoot. Also I think it's notable that Ansible, previously an open-source project, is owned by RedHat. Although Ansible works equally well with RedHat and Ubuntu based Linux distros, I still think it doesn't work well in mixed environments. 

Also because Ansible can make many changes at scale, user error can spell disaster. And if you make a mistake you can't easily reverse the damage. This is why you need to be very careful using Ansible in corporate environments; I suggest some best practices later.

The easiest way to think of Ansible is that it's an automation tool consisting of a list of servers and scripts. The list of servers is called an inventory and the scripts are caƒlled playbooks.

Let's see how we can automate some tasks, first on a web server with RockyLinux, then on another server with Ubuntu.

## Setup Webserver (1)

The `setup-webserver-1.yaml` playbook replaces the manual steps we needed to perform to configure a server running Rocky Linux in preparation for running our Flask application. Since our application runs as a container, we need to install docker. When invoking playbooks, we need to refer to an inventory file. The inventory file we have prepared, `inventory.ini`, has a file format called INI. Essentially it is a flat file, with one server per line.

As a pre-requisite, copy our public key to the VM.

```sh
ssh-copy-id root@<ip.of.server>
```

To run the playbook:

```sh
ansible-playbook -i inventory.ini setup-webserver-1.yaml
```

Whenever starting a new Ansible project or adding a new inventory item, I usually test the connection to the server using the `debug` task. This ensures that Ansible is able to SSH to the server; obviously if SSH does not work then Ansible can't run any other tasks.

This is followed by tasks to update the yum repository, update all existing packages, installing Docker and starting the Docker Daemon. Note that the `package` task will work with both Ubuntu or RedHat, while yum_repository will only work on RedHat. 

It seems that many people use Ansible with exactly this pattern: hosts in INI format and playbooks with a collection of tasks. However I believe the real power of Ansible is it's roles.

## Setup Docker User

Although the root user is able to communicate with the docker daemon, it is a best practice to create a separate user for this. In fact, what we should do is create a non-root user (called *admin* in our case) for interactive SSH sessions and add the user to the docker group.

```sh
ansible-playbook -i inventory.ini setup-docker-user.yaml
```

## Setup Registry

In order to pull/push images to docker registry, we need to login to dockerhub. Although we could add these tasks to the previous playbook, we'll add a new one called `setup-registry`. To run it:

```sh
 ansible-playbook -i inventory.ini setup-registry.yaml  -e docker_user=<username> -e docker_pass=<password>
```

Check  ~admin/.docker/config.json again and the credentials should be there.

## Setup Webapp (1)

The `setup-webapp-1.yaml` playbook copies the docker-compose file from the kickstart directory to the server over SSH. Then it runs the docker-compose file and starts the services. The builtin `copy` task is one of the most useful Ansible tasks. While it assumes you want to copy a local file to a remote server, you can also copy a remote file to a different location using `remote_src` or copy a local file to a different location using `delegate_to`. 

To run it:

```sh
ansible-playbook -i inventory.ini setup-webapp-1.yaml 
```

You should be able to see the application running on the VM.

```sh
http://<ip.of.vm>:5000
```

If you look at `setup-webapp-1.yaml`, you'll see that the playbook copies a docker compose file from the kickstart directory. I don't recommend using relative file paths when copying files to remote servers. This is because it'ss easy to lose track which files are used by which playbooks.

In the next example, we'll look at roles which solves this and other limitations of task-based playbooks.

## Setup Webserver (2)

In `setup-webserver-2.yaml`, we invoke 4 roles that accomplish what we've done so far. In Ansible, roles are like functions in other languages. They are essentially reusable blocks of code that can be called from playbooks. Each role that you define has it's own directory in the `roles` subdirectory; moreover, roles have a very-well defined directory layout that must be followed according to the documentation. 

The list of roles that are invoked from top to bottom. The role `docker` installs docker and starts the Focker daemon as before. The role `docker_user` creates the user who will interact with the Docker daemon. The role `registry` logs into dockerhub. Finally, the role `webapp-compose` uploads the docker compose file to the server (now located in the files directory), brings up the services, and checks that the URL of the web application is available. 

Before invoking this playbook, it can be validating to stop the containers, removing images, and logging out of docker hub. Then,

```sh
 ansible-playbook -i inventory.ini setup-webserver-2.yaml  -e docker_user=<username> -e docker_pass=<password>
```

Afterwards, we should still see the application running on the VM.

```sh
http://<ip.of.vm>:5000
```

## Update Webapp (1)

The `update-webapp-1.yaml` playbook just invokes the webapp-compose role. This playbook illustrates how roles can be reused across playbooks as if invoking a function. It we were to push a new version of the events-app application, this playbook can be used to update the container on the server with the latest version.

```sh
 ansible-playbook -i inventory.ini update-webapp-1.yaml
```

However, simply updating containers to the `latest` version is imprecise. What we really want to do is to update a container to a specific version. Another way to look at the problem is the latest version of a container may have issues and thus we need to run the latest stable version. 

If docker-compose.yaml happened to be a shell script, maybe we would write something like this:

```sh
CONTAINER_VERSION="1.0"

docker pull tarof429/events-app:${CONTAINER_VERSION}
```

Let's see how we can solve this problem.

## Update Webapp (2)

The `update-webapp-2` playbook invokes a modified version of our role, now called `webapp-compose2`. Instead of the `copy` task, we now use `template` to use Jinja2 to make use of the CONTAINER_VERSION variable (defined in the `vars` directory). However, note that CONTAINER_VERSION is defined to have the value of 1.0. If we don't have this version in docker registry, then docker pull will fail. To specify a different version, what we can do is specify it on the command-line.

```sh
ansible-playbook -i inventory.ini update-webapp-2.yaml -e CONTAINER_VERSION=latest
```

I usually specify variables *after* the playbook in case more variables need to be defined.

## Setup Ubuntu Server

Suppose we also have an Ubuntu server that we want to use to run docker containers. Perhaps we want to use this server to perform tasks like building the webapp container. In fact, perhaps it's our CI/CD server that we want to use for the following tasks:

- Poll github for changes
- Build webapp container
- Push the container to dockerhub
- Push the container to our deployment server
- Commit any changes to github

To do any of these tasks, we first need to install docker on it. This leads us to a problem because the playbooks that we have used so far assume that we are using a RedHat-based Linux distro. 

The `docker2` role takes care of this issue by performing tasks conditionally based on the Linux distribution. To accomplish this, we use Ansible facts, which Ansible gathers every time it connects to an inventory item. Ansible facts are an important part of Ansible and include all kinds of information related to the OS and hardware. To access each bit of information, we need to refer to it by its hash name, so in our case `ansible_facts['os_family']`.

There is another problem: on Ubuntu, the user that we use to connect to the server is `ubuntu` not `root`, and, as a best practice, we don't want `ubuntu` to have the ability to change to any user. To handle this issue, we now invoke the `registry2` role; this role becomes root user and generates `docker.config` under /home/admin/.docker.

To invoke this playbook,

```sh
 ansible-playbook -i inventory2.ini setup-vms.yaml -e docker_user=<username> -e docker_pass=<token>
```

Below is sample output:

```sh
$  ansible-playbook -i inventory2.ini setup-vms.yaml -e docker_user=<username> -e docker_pass=<token>

PLAY [all] *********************************************************************

TASK [Gathering Facts] *********************************************************
ok: [ubuntu_server]
ok: [webserver]

TASK [update_packages : Update packages] ***************************************
changed: [webserver]
changed: [ubuntu_server]

TASK [docker2 : Print distro] **************************************************
ok: [webserver] => {
    "msg": "Installing docker on RedHat"
}
ok: [ubuntu_server] => {
    "msg": "Installing docker on Debian"
}

TASK [docker2 : Add docker repo - RedHat] **************************************
changed: [ubuntu_server]
changed: [webserver]

TASK [docker2 : Install docker - RedHat] ***************************************
skipping: [ubuntu_server]
ok: [webserver]

TASK [docker2 : Check if docker script exists] *********************************
changed: [ubuntu_server]
changed: [webserver]

TASK [docker2 : Install docker - Debian] ***************************************
changed: [webserver]
changed: [ubuntu_server]

TASK [docker2 : Run install script - Debian] ***********************************
changed: [webserver]
changed: [ubuntu_server]

TASK [docker2 : Enable docker daemon] ******************************************
changed: [ubuntu_server]
changed: [webserver]

TASK [docker_user : Create docker user] ****************************************
changed: [ubuntu_server]
changed: [webserver]

TASK [registry2 : Create Docker config directory for admin] ********************
changed: [ubuntu_server]
changed: [webserver]

TASK [registry2 : Login to docker registry] ************************************
changed: [ubuntu_server]
changed: [webserver]

PLAY RECAP *********************************************************************
ubuntu_server              : ok=8    changed=1    unreachable=0    failed=0    skipped=4    rescued=0    ignored=0   
webserver                  : ok=10   changed=0    unreachable=0    failed=0    skipped=2    rescued=0    ignored=0   
```

## YAML Inventory

The file `inventory3.yaml` illustrates how to declare inventory in YAML format. This format gives great flexibility in defining servers and groups of servers. The `ping.yaml` playbook can be used to illustrate these principles.

For example, if we want to target all servers:

```sh
ansible-playbook -i inventory3.yaml ping.yaml -e "myhosts=all"
```

To target just Rocky servers:

```sh
ansible-playbook -i inventory3.yaml ping.yaml -e "myhosts=rocky"
```

To target just Ubuntu servers:

```sh
ansible-playbook -i inventory3.yaml ping.yaml -e "myhosts=ubuntu"
```

To target just `rocky_vm`:

```sh
ansible-playbook -i inventory3.yaml ping.yaml -e "myhosts=rocky_vm"
```

We can also use wildcards to target any inventory running Rocky:

```sh
ansible-playbook -i inventory3.yaml ping.yaml -e "myhosts=rocky*"
```

To target Digital Ocean droplets:

```sh
ANSIBLE_CONFIG=myansible2.cfg ansible-playbook -i inventory-do.yaml ping.yaml -e "myhosts=all"
```

## [Vaults and ansible.cfg](#vaults_and_ansible_cfg)

Vaults are a way to store secrets such as Docker registry credentials. Frst, we must create a vault using `ansible-vault create <vault file>`.

```sh
ansible-vault create myvault
```

Ansible will ask for a password for the vault. Once the vault is created, we need to add entries to it. The format will be like:

```sh
docker_user: <username>
docker_pass: <token>
```

The next step is to tell our playbook to use this vault.

```sh
- hosts: "{{ myhosts }}"
  vars_files:
    - myvault
  roles:
    - registry2
```

However, at this point we should create `ansible.cfg` to point to a location on our filesystem which contains the vault password. 

```sh
[defaults]
inventory = inventory3.yaml
editor = vim
vault_password_file = ~/.vault_pass
```

This will allow us to invoke the registry2 role without specifying credentials on the command-line. Although by convention the filename should be ansible.cfg, for illustration purposes we use myansible.cfg.

```sh
$ ANSIBLE_CONFIG=myansible.cfg ansible-playbook setup-registry2.yaml -e "myhosts=ubuntu" 

PLAY [ubuntu] ******************************************************************

TASK [Gathering Facts] *********************************************************
information.
ok: [ubuntu_vm]

TASK [registry2 : Create Docker config directory for admin] ********************
ok: [ubuntu_vm]

TASK [registry2 : Login to docker registry] ************************************
ok: [ubuntu_vm]

PLAY RECAP *********************************************************************
ubuntu_vm                  : ok=3    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
```

With ansible.cfg and a vault in place, the command for setting up our VMs now looks like this:

```sh
$ ANSIBLE_CONFIG=myansible.cfg ansible-playbook setup-vms2.yaml -e "myhosts=all" 
```

## [Configuring Digital Ocean Droplets](#configuring_droplets)

In theory, configuring Digital Ocean droplets to run our CI/CD pipeline and application should be no different than doing it for KVMs. However, a few changes were made to the Ansible scripts due to unexpected issues, including:

- Our ansible.cfg file that we had previously hard-coded the inventory file.
- Our *update_packages* role couldn't proceed because of an apt lock file. This might have been caused because of the way the Droplet was provisioned. 
- The *registry2* role did not change the owner of /home/admin/.docker/config.json. This error prevented the admin user from interacting with the docker daemon.

To run this role, run:

```sh
$ export ANSIBLE_CONFIG=myansible2.cfg 
$ ansible-playbook -i inventory-do.yaml -e "myhosts=all" setup-vms2.yaml
```

where myansible2.cfg looks something like this:

```sh
[defaults]
editor = vim
vault_password_file = ~/.vault_pass
```

Below is an example:

```sh
$ ansible-playbook -i inventory-do.yaml -e "myhosts=all" setup-vms2.yaml

PLAY [all] *********************************************************************

TASK [Gathering Facts] *********************************************************
[WARNING]: Host 'web-server' is using the discovered Python interpreter at '/usr/bin/python3.12', but future installation of another Python interpreter could cause a different interpreter to be discovered. See https://docs.ansible.com/ansible-core/2.21/reference_appendices/interpreter_discovery.html for more information.
ok: [web-server]
[WARNING]: Host 'cicd-server' is using the discovered Python interpreter at '/usr/bin/python3.12', but future installation of another Python interpreter could cause a different interpreter to be discovered. See https://docs.ansible.com/ansible-core/2.21/reference_appendices/interpreter_discovery.html for more information.
ok: [cicd-server]

TASK [update_packages : Wait for apt locks] ************************************
changed: [web-server]
changed: [cicd-server]

TASK [update_packages : Update all packages] ***********************************
changed: [web-server]
changed: [cicd-server]

TASK [update_packages : Install git] *******************************************
ok: [web-server]
ok: [cicd-server]

TASK [docker2 : Print distro] **************************************************
ok: [cicd-server] => {
    "msg": "Installing docker on Debian"
}
ok: [web-server] => {
    "msg": "Installing docker on Debian"
}

TASK [docker2 : Add docker repo - RedHat] **************************************
skipping: [cicd-server]
skipping: [web-server]

TASK [docker2 : Install docker - RedHat] ***************************************
skipping: [cicd-server]
skipping: [web-server]

TASK [docker2 : Check if docker script exists] *********************************
ok: [web-server]
ok: [cicd-server]

TASK [docker2 : Install docker - Debian] ***************************************
changed: [web-server]
changed: [cicd-server]

TASK [docker2 : Run install script - Debian] ***********************************
changed: [web-server]
changed: [cicd-server]

TASK [docker2 : Enable docker daemon] ******************************************
ok: [web-server]
ok: [cicd-server]

TASK [docker2 : Install docker-compose] ****************************************
ok: [web-server]
ok: [cicd-server]

TASK [docker_user : Create docker user] ****************************************
changed: [web-server]
changed: [cicd-server]

TASK [registry2 : Create Docker config directory for admin] ********************
changed: [web-server]
changed: [cicd-server]

TASK [registry2 : Login to docker registry] ************************************
changed: [web-server]
changed: [cicd-server]

TASK [registry2 : Fix permissions] *********************************************
changed: [web-server]
changed: [cicd-server]

PLAY RECAP *********************************************************************
cicd-server                : ok=14   changed=8    unreachable=0    failed=0    skipped=2    rescued=0    ignored=0   
web-server                 : ok=14   changed=8    unreachable=0    failed=0    skipped=2    rescued=0    ignored=0   
```

## Patching

Patching is a very common activity for VMs. The *patch* role takes care of this. Using the *reboot* role is a good idea to ensure the kernels are loading the latest kernel.

## [Updating Jenkins Credentials - Digital Ocean Managed Database](#jenkins_credentials_for_dodb)

The *jenkins_managed_db_credentials* role updates Jenkins credentials needed to use the Digital Ocean managed database as a backend for the events app. Use this role when deploying the app with managed PostgreSQL. 

```sh
ANSIBLE_CONFIG=myansible2.cfg \
ansible-playbook -i inventory-do.yaml \
-e "my_jenkins_user=redacted" \
-e "my_jenkins_password=redacted" \
-e "db_user=redacted" \
-e "db_pass=redacted" \
-e "db_host=redacted" \
-e "db_name=redacted" \
jenkins_managed_db_credentials.yaml 
```

## [Updating Jenkins Credentials - CI/CD Server Key][#jenkins_credentials_for_cicd_server_key]

The *jenkins_cicd_server_key* role updates Jenkins credentials with the private key of the cicd-server where Jenkins is running.

To run this role with KVM servers:

```sh
ANSIBLE_CONFIG=myansible2.cfg \
ansible-playbook -i inventory4.yaml \
-e "myhosts=cicd-server-1" \
-e "jenkins_url=redacted" \
-e "my_jenkins_user=redacted" 
-e "my_jenkins_password=redacted" \
jenkins_cicd_server_key.yaml
```

## [Deploy App using Ansible](#deploy_app_using_ansible)

The *deploy_app* role deploys the application to DigitalOcean using Ansible. Its use begins with Jenkinsfile-20 and invokes an Ansible role that copies a Jinja2 template of the docker composefile to the deployment server. Using Ansible for deployment means we have less code in the Jenkinsfile to maintain. However, troubleshooting failed deployments is much harder compared with the more tedious method of using the shell in the Jenkinsfile.

Steps:

1. First create a text file containing a password that will be used with the vault:

```sh
# ansible-vault-password
reacted
```

2. Next create a vault called *ansible-vault-file* with the following content:

```sh
EDITOR=vim ansible-vault create ansible-vault-file --vault-password-file ansible-vault-password
DEPLOYMENT_SERVER: redacted
RUNTIME_MODE: prod
DB_USER: redacted
DB_PASS: redacted
DB_HOST: redacted
DB_PORT: redacted
DB_NAME: redacted
MESSAGE_BROKER_TYPE: rabbitmq
docker_user: redacted
docker_pass: redacted
```

To edit this file, run:

```sh
EDITOR=vim ansible-vault edit ansible-vault-file --vault-password-file /home/taro/Downloads/ansible-vault-password
```

3. Upload both as secret files to Jenkins.

For troubleshooting,

- Verify the generated docker compose file on the deployment server. Verify the database host, name, port and password are correct. If not, fix the file secret, upload it to Jenkins, and run the build again.
- Look at the proceses in the container. They can offer information about the runtime environment.
- Check application logs.

Still having trouble running the Ansible playbook from Jenkins?

If you see an error from Jenkins like:

```sh
[ERROR]: Task failed: Failed to connect to the host via ssh: Host key verification failed.
fatal: [web_server_1]: UNREACHABLE! => {"changed": false, "msg": "Task failed: Failed to connect to the host via ssh: Host key verification failed.", "unreachable": true}
```

This isn't an Ansible error, really. Make sure the jenkins user from the jenkins container can SSH to the Droplet as admin!

## Updated inventory files

The `inventory-cloud.yaml` file can be used to configure any server but requires environment variables to be set.

The `inventory-kvm.yaml` file is used for KVMs.

Incidentally, to be able to SSH to AWS instances you need to specify the PEM file like this:

```sh
 $ ansible-playbook -i inventory-cloud.yaml -e "DEPLOYMENT_SERVER=redacted" -e "DEPLOYMENT_USER=redacted" ping.yaml -e "myhosts=all" -e "ansible_ssh_private_key_file=redacted"

PLAY [all] ***************************************************************************************************************************

TASK [Gathering Facts] ***************************************************************************************************************
ok: [web_server_1]

TASK [Ping] **************************************************************************************************************************
ok: [web_server_1] => {
    "msg": "Pong!"
}

PLAY RECAP ***************************************************************************************************************************
web_server_1               : ok=2    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0   
```


## References

https://docs.ansible.com/projects/ansible/latest/playbook_guide/playbooks_vars_facts.html
