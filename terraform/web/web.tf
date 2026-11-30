# Everything the database stage exports (host name, client secret name) comes from its
# local state; apply that stage first.
data "terraform_remote_state" "database" {
  backend = "local"

  config = {
    path = "${path.module}/../database/terraform.tfstate"
  }
}

locals {
  labels       = { app = "dx-web-server" }
  db_host      = data.terraform_remote_state.database.outputs.db_host
  database_url = "postgresql://root@${local.db_host}:26257/defaultdb?sslmode=verify-full&sslrootcert=/certs/ca.crt&sslcert=/certs/client.root.crt&sslkey=/certs/client.root.key"
}

resource "kubernetes_deployment_v1" "web" {
  metadata {
    name   = "dx-web-server"
    labels = local.labels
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
        container {
          name              = "dx-web-server"
          image             = var.web_image
          image_pull_policy = "Never"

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
            name  = "DATABASE_URL"
            value = local.database_url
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
            name       = "db-certs"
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

        # The chart's own client secret, presented under the file names the app expects.
        volume {
          name = "db-certs"

          secret {
            secret_name  = data.terraform_remote_state.database.outputs.client_secret_name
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
    name = "dx-web-server"
  }

  spec {
    type     = "LoadBalancer"
    selector = local.labels

    # k3s servicelb binds every LoadBalancer port as a hostPort on each node. The
    # CockroachDB public service already holds 8080 (its HTTP port), so this one uses
    # 8081; the k3d load balancer maps host 8080 to it (see k3d/ci.yaml).
    port {
      protocol    = "TCP"
      port        = 8081
      target_port = 8080
    }
  }

  # The ping step checks reachability; do not block apply on the load balancer address.
  wait_for_load_balancer = false
}
