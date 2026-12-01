output "db_host" {
  description = "Full in-cluster DNS name of the CockroachDB public service."
  value       = local.db_host
}

output "db_namespace" {
  description = "Namespace CockroachDB runs in."
  value       = kubernetes_namespace_v1.db.metadata[0].name
}

output "client_secret_name" {
  description = "Secret holding the root client certificates (ca.crt, tls.crt, tls.key)."
  value       = data.kubernetes_secret_v1.client.metadata[0].name
}

output "app_password" {
  description = "Password of the least-privilege application role (user: app)."
  value       = random_password.app.result
  sensitive   = true
}
