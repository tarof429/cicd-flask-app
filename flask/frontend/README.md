# Community Calendar App

## Introduction

This is the Flask web application for creating and managing events. The tech stack includes:

- Flask
- Models
- Factories
- Templates
- Forms
- Configurations
- Migrations
- Tests

## Screenshots

<img src="images/welcome_page.png" alt="Welcome Page" />
Welcome page

<img src="images/events.png" alt="Events" />
Events page

<img src="images/user_profile.png" alt="User Profile" />
User profile

<img src="images/notification_settings.png" alt="Notification Settings" />
Notification settings

<img src="images/email_notification.png" alt="Emali Notification" />
Email notification

## Initial Setup

This application uses a virtual environment using `pip`. Below is an example of how to create the virtual environment with a directory called venv.

```sh
python -m venv venv
```

To activate it, run:

```sh
. ./venv/bin/activate
```

To deactivate it, run

```sh
deactivate
```

## Creating the database

This Flask application uses migrations to initialize the database. Tables are created based on classes defined in `models.py`. Because both `models.py` and `app.py` need a reference to the same SQLAlchemy object, this object is instantiated within `models.py` (see the section on Factories and extensions at https://flask.palletsprojects.com/en/stable/patterns/appfactories/), 

To initialize the database:

```sh
FLASK_APP=events_app flask db init
```

To create a migration:

```sh
FLASK_APP=events_app flask db migrate -m "Initial"
```

Create the events table:

```sh
FLASK_APP=events_app flask db upgrade
```

If the migration fails, an easy workaround is:

1. Backup the database.

```sh
cp instance/events.db instance/event.db.backup
```

2. Delete the database.

```sh
rm instance/events.db
```

3. Migrate the database.

```sh
 FLASK_APP=events_app flask db upgrade
 ```

 4. Check the integrity of the database.

 ```sh
 FLASK_APP=events_app flask db check
 ```

 5. Create a migration.

 ```sh
FLASK_APP=events_app flask db migrate -m "Add user model"
```

6. Upgrade the database.

```sh
FLASK_APP=events_app flask db upgrade
```

## Usage

To run the application (whith no message broker):

```sh
FLASK_APP=events_app MESSAGE_BROKER_TYPE=none flask run
```

Use the following command if you need to runthe application and access the application from another host:

```sh
FLASK_APP=events_app MESSAGE_BROKER_TYPE=none flask run --host=0.0.0.0
```

To access the application, point your browser to:

```sh
http://localhost:5000
```

To run the application with an external rabbitmq (for example, rabbitmq running in a container):

```sh
FLASK_APP=events_app MESSAGE_BROKER_TYPE=rabbitmq RABBITMQ_USER=user RABBITMQ_PASS=password RABBITMQ_HOST=localhost RABBITMQ_VHOST=rabbitmq flask run --host=0.0.0.0
 ```

If the application is configured to send messages to rabbitmq, then after adding an event, the following will show up in the log:

```sh
[2026-10-21 21:01:27,103] INFO in app: Publishing message for event: Go walking
```

To run non-integration tests:

```sh
python -m pytest --ignore **/integration
```

To run all the tests (rabbitmq must be running):

```sh
MESSAGE_BROKER_TYPE=rabbitmq RABBITMQ_USER=user RABBITMQ_PASS=password RABBITMQ_HOST=localhost RABBITMQ_VHOST=rabbitmq python -m pytest
```

## Upgrading packages

Open 3 terminals.

### Terminal 1

Uppgrade one package in requirements.txt by running:

```sh
pip install --upgrade package-name
```

Update requirements.txt.

```sh
pip freeze > requirements.txt
```

### Terminal 2

Build the test image and push it to the local registry.

```sh
docker build -f docker/Dockerfile.test4 -t localhost:3000/events-app-test:latest .
docker push localhost:3000/events-app-test:latest
```

### Terminal 3

Run the tests.

```sh
PRIVATE_REGISTRY_SERVER=localhost PRIVATE_REGISTRY_PORT=3000 PRIVATE_REPOSITORY=events-app-test PRIVATE_EVENT_APP_REPOSITORY=events-app-test IMAGE_TAG=latest docker compose -f docker-compose-test5.yaml up --abort-on-container-exit --exit-code-from app
 ```

If that was so successful, then most likeley the upgrade was succesful!


## Create admin user

The following command will create the *admin* user with the default password and is interactive.

```sh
FLASK_APP=events_app MESSAGE_BROKER_TYPE=none flask auth create
```

The following command will create the *admin* user with a password that the user supplies. Use this command if you can no longer login as admin from the UI.

```sh
FLASK_APP=events_app MESSAGE_BROKER_TYPE=none flask auth create --force --pswd <secret.password>
```