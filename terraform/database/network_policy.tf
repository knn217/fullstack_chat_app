# Ingress to the database namespace is denied unless one of the rules below allows it.
# Egress is not restricted. Tools on the host use kubectl port-forward, which enters the
# pod's own network namespace and is not subject to this policy.
resource "kubernetes_network_policy_v1" "db_ingress" {
  metadata {
    name      = "db-ingress"
    namespace = kubernetes_namespace_v1.db.metadata[0].name
  }

  spec {
    pod_selector {}
    policy_types = ["Ingress"]

    # CockroachDB nodes talk to each other, and the chart's jobs (init, certificates) talk
    # to the nodes: everything inside the namespace.
    ingress {
      from {
        pod_selector {}
      }
    }

    # The application.
    ingress {
      from {
        namespace_selector {
          match_labels = { "kubernetes.io/metadata.name" = "web" }
        }
      }
      ports {
        port     = "26257"
        protocol = "TCP"
      }
    }
  }
}
