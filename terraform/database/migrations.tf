locals {
  db_host = "${helm_release.cockroachdb.name}-cockroachdb-public.${kubernetes_namespace_v1.db.metadata[0].name}.svc.cluster.local"

  migrations_dir = abspath("${path.root}/../../migrations")
  # the repo's migrations plus the platform SQL (roles and grants, see app_role.tf)
  migration_data = merge(
    { for f in sort(fileset(local.migrations_dir, "*.sql")) : f => file("${local.migrations_dir}/${f}") },
    local.platform_sql,
  )
  # a new set of migrations gives new object names, so the (immutable) Job is replaced
  migrations_hash = substr(sha256(jsonencode(local.migration_data)), 0, 8)

  jdbc_url = "jdbc:postgresql://${local.db_host}:26257/defaultdb?sslmode=verify-full&sslrootcert=/certs/ca.crt&sslcert=/certs/client.root.crt&sslkey=/pk8/client.key.pk8&tcpKeepAlive=true&socketTimeout=0&connectTimeout=30"
}

resource "kubernetes_config_map_v1" "migrations" {
  metadata {
    name      = "flyway-migrations-${local.migrations_hash}"
    namespace = kubernetes_namespace_v1.db.metadata[0].name
  }

  data = local.migration_data
}

# Runs in the database namespace, which the network policy allows, straight against the
# service: no tunnel. Kubernetes retries the pod (backoff_limit) if the connection is cut.
# Flyway connects as root (client certificate); the application role is created by the
# platform callbacks and uses a password.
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
          name    = "flyway"
          image   = "redgate/flyway:13.6.0"
          command = ["sh", "-c", "exec flyway '-url=${local.jdbc_url}' -user=root -locations=filesystem:/flyway/sql -executeInTransaction=false -connectRetries=30 -placeholders.app_password=\"$APP_PASSWORD\" migrate"]

          env {
            name = "APP_PASSWORD"

            value_from {
              secret_key_ref {
                name = kubernetes_secret_v1.app_password.metadata[0].name
                key  = "password"
              }
            }
          }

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
