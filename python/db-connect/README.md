# db-connect

## Introduction

A Python client to test the connect to Postgres.

### Building

```sh
docker build -t dbc .
```

## Usage

```sh
docker run --name dbc --rm dbc --help
Usage: dbc [OPTIONS]

Options:
  --host TEXT      Hostname
  --db TEXT        Database
  --port TEXT      Port  [default: 5432]
  --username TEXT  Username
  --password TEXT  Password
  --help           Show this message and exit.
```