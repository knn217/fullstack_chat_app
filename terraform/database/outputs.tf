output "db_host" {
  description = "In-cluster DNS name of the CockroachDB public service."
  value       = "${helm_release.cockroachdb.name}-cockroachdb-public"
}

output "client_secret_name" {
  description = "Secret holding the root client certificates (ca.crt, tls.crt, tls.key)."
  value       = data.kubernetes_secret_v1.client.metadata[0].name
}
