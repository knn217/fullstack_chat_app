locals {
  db_host = "${helm_release.cockroachdb.name}-cockroachdb-public.${kubernetes_namespace_v1.db.metadata[0].name}.svc.cluster.local"

  migrations_dir  = abspath("${path.root}/../../migrations")
  migration_files = sort(fileset(local.migrations_dir, "*.sql"))
  # a new set of migrations gives new object names, so the (immutable) Job is replaced
  migrations_hash = substr(sha256(join("", [for f in local.migration_files : filesha256("${local.migrations_dir}/${f}")])), 0, 8)

  jdbc_url = "jdbc:postgresql://${local.db_host}:26257/defaultdb?sslmode=verify-full&sslrootcert=/certs/ca.crt&sslcert=/certs/client.root.crt&sslkey=/pk8/client.key.pk8&tcpKeepAlive=true&socketTimeout=0&connectTimeout=30"
}

resource "kubernetes_config_map_v1" "migrations" {
  metadata {
    name      = "flyway-migrations-${local.migrations_hash}"
    namespace = kubernetes_namespace_v1.db.metadata[0].name
  }

  data = { for f in local.migration_files : f => file("${local.migrations_dir}/${f}") }
}

# Runs in the database namespace, which the network policy allows, straight against the
# service: no tunnel. Kubernetes retries the pod (backoff_limit) if the connection is cut.
resource "kubernetes_job_v1" "flyway" {
  metadata {
    name      = "flyway-${local.migrations_hash}"
    namespace = kubernetes_namespace_v1.db.metadata[0].name
  }

  spec {
    backoff_limit = 2

    template {
      metadata {
        labels = { "app.kubernetes.io/component" = "migrate" }
      }

      spec {
        restart_policy = "Never"

        # pgjdbc cannot read CockroachDB's PEM key: convert it to PKCS#8 DER.
        init_container {
          name    = "pk8"
          image   = "alpine/openssl:3.5.9"
          command = ["sh", "-c", "openssl pkcs8 -topk8 -inform PEM -outform DER -in /certs/client.root.key -out /pk8/client.key.pk8 -nocrypt && chmod 0644 /pk8/client.key.pk8"]

          volume_mount {
            name       = "certs"
            mount_path = "/certs"
            read_only  = true
          }
          volume_mount {
            name       = "pk8"
            mount_path = "/pk8"
          }
        }

        container {
          name  = "flyway"
          image = "redgate/flyway:13.6.0"
          args = [
            "-url=${local.jdbc_url}",
            "-user=root",
            "-locations=filesystem:/flyway/sql",
            "-executeInTransaction=false",
            "-connectRetries=30",
            "migrate",
          ]

          volume_mount {
            name       = "certs"
            mount_path = "/certs"
            read_only  = true
          }
          volume_mount {
            name       = "pk8"
            mount_path = "/pk8"
            read_only  = true
          }
          volume_mount {
            name       = "migrations"
            mount_path = "/flyway/sql"
            read_only  = true
          }
        }

        volume {
          name = "certs"

          secret {
            secret_name  = data.kubernetes_secret_v1.client.metadata[0].name
            default_mode = "0444"

            items {
              key  = "ca.crt"
              path = "ca.crt"
            }
            items {
              key  = "tls.crt"
              path = "client.root.crt"
            }
            items {
              key  = "tls.key"
              path = "client.root.key"
            }
          }
        }

        volume {
          name = "pk8"

          empty_dir {}
        }

        volume {
          name = "migrations"

          config_map {
            name = kubernetes_config_map_v1.migrations.metadata[0].name
          }
        }
      }
    }
  }

  # apply waits until the Job succeeded (or fails when it ran out of retries)
  wait_for_completion = true

  timeouts {
    create = "10m"
    update = "10m"
  }

  depends_on = [helm_release.cockroachdb]
}
