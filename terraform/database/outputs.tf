output "db_host" {
  description = "Full in-cluster DNS name of the CockroachDB public service."
  value       = "${helm_release.cockroachdb.name}-cockroachdb-public.${kubernetes_namespace_v1.db.metadata[0].name}.svc.cluster.local"
}

output "db_namespace" {
  description = "Namespace CockroachDB runs in."
  value       = kubernetes_namespace_v1.db.metadata[0].name
}

output "client_secret_name" {
  description = "Secret holding the root client certificates (ca.crt, tls.crt, tls.key)."
  value       = data.kubernetes_secret_v1.client.metadata[0].name
}
