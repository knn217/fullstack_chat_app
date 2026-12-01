resource "kubernetes_namespace_v1" "db" {
  metadata {
    name = "db"

    # Enforce what the CockroachDB chart and the migration Job already satisfy; warn
    # (without blocking) about everything the stricter "restricted" level would flag.
    labels = {
      "pod-security.kubernetes.io/enforce" = "baseline"
      "pod-security.kubernetes.io/warn"    = "restricted"
    }
  }
}
