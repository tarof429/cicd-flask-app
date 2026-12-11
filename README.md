# CI/CD & Cloud Infrastructure Project

## Introduction

This is a containerized, multi-service web application using Python/Flask, Go, PostgreSQL, and RabbitMQ, incorporating asynchronous messaging between services. 

I designed and implemented an end-to-end CI/CD pipeline using Jenkins to test, build, publish, and deploy the containerized applications across KVM, DigitalOcean, and AWS environments.

Infrastructure provisioning and server configuration is automated using OpenTofu and Ansible across local virtualization and cloud platforms. 

This project includes automated unit and integration testing to validate application changes before deployment. Infrastructure and container health monitoring and notification is established with Prometheus and Grafana.

## User Interface

Below is a screenshot showing an event after it has been added to the database.

<img src="images/events.png" />

More screenshots of the application can be found in the **flask** subdirectory.

## Architecture

The main applicaton is written in Python and uses the Flask web framework. When a user creates a new event, the information is saved to PostgresSQL and an asynchronous message is sent to RabbitMQ. This is consumed by the EventConsumer, written in Go, which processes the information and send an email message to an email server/client, Mailpit. 

The asynchronous communcation between the Flask application and the Event Consumer illustrates decoupling of microservices.

```mermaid
flowchart LR
    A[Flask app] -->|Save event|B[PostgresSQL]
    A -->|Send message|C[RabbitMQ]
    D[Event Consumer] -->|Read from queue|C
    D -->|Send Email| E[Mailpit]
```

## Docker services

When the application is deployed using Docker, the following containers will be started.

```sh
$ docker compose ps
NAME                             IMAGE                                COMMAND                  SERVICE         CREATED          STATUS                    PORTS
cicd-flask-app-app-1             tarof429/events-app:0f01a40-60       "./entrypoint.sh"        app             16 minutes ago   Up 16 minutes             0.0.0.0:5000->5000/tcp, [::]:5000->5000/tcp
cicd-flask-app-db-1              postgres:14.24-alpine3.24            "docker-entrypoint.s…"   db              16 minutes ago   Up 16 minutes (healthy)   5432/tcp
cicd-flask-app-eventconsumer-1   tarof429/event-consumer:0f01a40-60   "./event-consumer"       eventconsumer   16 minutes ago   Up 16 minutes             
cicd-flask-app-mailpit-1         axllent/mailpit                      "/mailpit"               mailpit         16 minutes ago   Up 16 minutes (healthy)   0.0.0.0:1025->1025/tcp, [::]:1025->1025/tcp, 0.0.0.0:8025->8025/tcp, [::]:8025->8025/tcp, 1110/tcp
cicd-flask-app-rabbitmq-1        rabbitmq:4.3.6-management-alpine     "docker-entrypoint.s…"   rabbitmq        16 minutes ago   Up 16 minutes (healthy)   4369/tcp, 5671-5672/tcp, 15671/tcp, 15691-15692/tcp, 25672/tcp, 0.0.0.0:15672->15672/tcp, [::]:15672->15672/tcp
```

In cloud environments, the Jenkins CI/CD pipeline script deploys the application using Ansible. The template that is used for the for docker compose file does not include PostgresSQL. For these environments, an external database service is required. Instead of provisioning the database manually, it is recommended to use the OpenTofu plan for each cloud provider.

## The CI/CD pipeline

The Jenkins pipeline takes care of polling git for changes, running tests, publishing docker images and deploying containers on remote servers. Below is a screenshot from Jenkins that shows an overview of the pipeline.

<img src="images/stage_overview.png" />

Below is a conceptual diagram of the CI/CD pipeline.

```mermaid
flowchart TD
    Git --> Pipeline[Jenkins]
    Pipeline --> Tests
    Tests --> Build[Build container]
    Build --> Registry[Docker Registry]
    Registry --> Server[Deployment Server]
```

## Disclaimer

This project is intended for learning purposes only, and is not intended to be used in a production environment.

## AI and training

The author does not consent to the use of this repository's contents for training machine-learning models or building datasets. This notice is a reservation of rights and is not a modification of the BSD-3-Clause license.