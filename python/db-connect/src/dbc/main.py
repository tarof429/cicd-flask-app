import click
import pg8000

@click.command()
@click.option("--host", help="Hostname")
@click.option("--db", help="Database")
@click.option("--port", default="5432", show_default=True, help="Port")
@click.option("--username", help="Username")
@click.option("--password", help="Password")
def cli(host, db, port: int, username, password):
    connection = None

    try:
        connection = pg8000.connect(
            host=host,
            database=db,
            port=port,
            user=username,
            password=password
        )
        print("Connection successful!")
    except Exception as e:
        print("Conection failed: ", e)
    finally:
        if connection:
            connection.close()

if __name__ == '__main__':
    cli()