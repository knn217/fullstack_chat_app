# Everything the database stage exports (host name, namespace, client secret name, the
# application role's password) comes from its local state; apply that stage first.
data "terraform_remote_state" "database" {
  backend = "local"

  config = {
    path = "${path.module}/../database/terraform.tfstate"
  }
}

locals {
  labels       = { app = "dx-web-server" }
  db_host      = data.terraform_remote_state.database.outputs.db_host
  database_url = "postgresql://app:${data.terraform_remote_state.database.outputs.app_password}@${local.db_host}:26257/defaultdb?sslmode=verify-full&sslrootcert=/certs/ca.crt"
}

resource "kubernetes_namespace_v1" "web" {
  metadata {
    name = "web"

    labels = {
      "pod-security.kubernetes.io/enforce" = "restricted"
    }
  }
}

# Only the public CA certificate is copied (a pod can only mount secrets of its own
# namespace); the root key never leaves the database namespace.
data "kubernetes_secret_v1" "db_client" {
  metadata {
    name      = data.terraform_remote_state.database.outputs.client_secret_name
    namespace = data.terraform_remote_state.database.outputs.db_namespace
  }
}

resource "kubernetes_secret_v1" "db_ca" {
  metadata {
    name      = "crdb-ca"
    namespace = kubernetes_namespace_v1.web.metadata[0].name
  }

  data = {
    "ca.crt" = data.kubernetes_secret_v1.db_client.data["ca.crt"]
  }
}

resource "kubernetes_secret_v1" "db_credentials" {
  metadata {
    name      = "crdb-app"
    namespace = kubernetes_namespace_v1.web.metadata[0].name
  }

  data = {
    url = local.database_url
  }
}

resource "kubernetes_deployment_v1" "web" {
  metadata {
    name      = "dx-web-server"
    namespace = kubernetes_namespace_v1.web.metadata[0].name
    labels    = local.labels
  }

  spec {
    replicas = 1

    selector {
      match_labels = local.labels
    }

    template {
      metadata {
        labels = local.labels
      }

      spec {
        automount_service_account_token = false

        security_context {
          run_as_non_root = true

          seccomp_profile {
            type = "RuntimeDefault"
          }
        }

        container {
          name              = "dx-web-server"
          image             = var.web_image
          image_pull_policy = "Never"

          security_context {
            allow_privilege_escalation = false
            run_as_non_root            = true

            capabilities {
              drop = ["ALL"]
            }
          }

          port {
            container_port = 8080
          }

          env {
            name  = "IP"
            value = "0.0.0.0"
          }
          env {
            name  = "PORT"
            value = "8080"
          }
          env {
            name = "DATABASE_URL"

            value_from {
              secret_key_ref {
                name = kubernetes_secret_v1.db_credentials.metadata[0].name
                key  = "url"
              }
            }
          }

          readiness_probe {
            http_get {
              path = "/ping"
              port = 8080
            }
            initial_delay_seconds = 3
            period_seconds        = 3
            failure_threshold     = 20
          }

          volume_mount {
            name       = "db-ca"
            mount_path = "/certs"
            read_only  = true
          }

          resources {
            limits = {
              cpu    = "500m"
              memory = "512Mi"
            }
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
          }
        }

        volume {
          name = "db-ca"

          secret {
            secret_name  = kubernetes_secret_v1.db_ca.metadata[0].name
            default_mode = "0444"
          }
        }
      }
    }
  }

  # apply waits for the rollout (wait_for_rollout defaults to true)
  timeouts {
    create = "3m"
    update = "3m"
  }
}

resource "kubernetes_service_v1" "web" {
  metadata {
    name      = "dx-web-server"
    namespace = kubernetes_namespace_v1.web.metadata[0].name
  }

  spec {
    type     = "LoadBalancer"
    selector = local.labels

    port {
      protocol    = "TCP"
      port        = 8080
      target_port = 8080
    }
  }

  # The ping step checks reachability; do not block apply on the load balancer address.
  wait_for_load_balancer = false
}
