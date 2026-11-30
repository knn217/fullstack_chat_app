resource "helm_release" "cockroachdb" {
  name       = "crdb"
  repository = "https://charts.cockroachdb.com/"
  chart      = "cockroachdb"
  version    = var.crdb_chart_version
  namespace  = kubernetes_namespace_v1.db.metadata[0].name

  # Do not wait for ready pods: the chart's init job is a post-install hook and the pods
  # only become ready after it ran, so waiting here would deadlock. Readiness is checked
  # afterwards (kubectl rollout status in the setup-cluster action).
  wait    = false
  timeout = 300

  values = [yamlencode({
    tls = {
      # the chart generates a self-signed CA plus node and client certificates itself
      enabled = true
    }
    statefulset = {
      replicas = 3
    }
    service = {
      public = {
        # k3s binds 26257 on the nodes, the k3d load balancer forwards the host port to it
        type = "LoadBalancer"
      }
    }
  })]
}
