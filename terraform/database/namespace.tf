resource "kubernetes_namespace_v1" "db" {
  metadata {
    name = "db"
  }
}
