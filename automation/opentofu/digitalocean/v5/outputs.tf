output "db_user" {
  value       = digitalocean_database_cluster.mydb.user
  description = "DB user"
}

output "db_private_host" {
  value       = digitalocean_database_cluster.mydb.private_host
  description = "DB private host"
}

output "db_port" {
  value       = digitalocean_database_cluster.mydb.port
  description = "DB port"
}

output "db_database" {
  value       = digitalocean_database_cluster.mydb.database
  description = "DB database"
}