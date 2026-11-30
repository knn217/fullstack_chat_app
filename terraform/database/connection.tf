# The chart's self-signer job creates this secret before the release is installed. The
# data source is read after the release (depends_on), so the secret exists by then.
data "kubernetes_secret_v1" "client" {
  metadata {
    name      = "crdb-cockroachdb-client-secret"
    namespace = kubernetes_namespace_v1.db.metadata[0].name
  }

  depends_on = [helm_release.cockroachdb]
}

locals {
  # <repo>/certs: where the local tools (psql, flyway, openssl) expect the root client certs
  certs_dir = abspath("${path.root}/../../certs")

  database_url = format(
    "postgresql://root@localhost:26257/defaultdb?sslmode=verify-full&sslrootcert=%s&sslcert=%s&sslkey=%s",
    local_sensitive_file.ca_crt.filename,
    local_sensitive_file.client_root_crt.filename,
    local_sensitive_file.client_root_key.filename,
  )
}

resource "local_sensitive_file" "ca_crt" {
  filename             = "${local.certs_dir}/ca.crt"
  content              = data.kubernetes_secret_v1.client.data["ca.crt"]
  file_permission      = "0644"
  directory_permission = "0755"
}

resource "local_sensitive_file" "client_root_crt" {
  filename             = "${local.certs_dir}/client.root.crt"
  content              = data.kubernetes_secret_v1.client.data["tls.crt"]
  file_permission      = "0644"
  directory_permission = "0755"
}

resource "local_sensitive_file" "client_root_key" {
  filename             = "${local.certs_dir}/client.root.key"
  content              = data.kubernetes_secret_v1.client.data["tls.key"]
  file_permission      = "0600"
  directory_permission = "0755"
}

output "database_url" {
  description = "Connection string for tools on this machine (client certs are written to ./certs). The database is not published on the host: run kubectl -n db port-forward svc/crdb-cockroachdb-public 26257:26257 first."
  value       = local.database_url
}
