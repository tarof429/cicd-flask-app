output "db_database" {
  value       = digitalocean_database_cluster.mydb.id
  description = "DB ID"
}