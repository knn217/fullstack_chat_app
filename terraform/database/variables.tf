variable "kubeconfig_path" {
  description = "Kubeconfig written by k3d."
  type        = string
  default     = "~/.kube/config"
}

variable "kube_context" {
  description = "kubectl context of the cluster created by scripts/k3d-cluster.sh."
  type        = string
  default     = "k3d-ci"
}

variable "crdb_chart_version" {
  description = "Version of the cockroachdb Helm chart; its appVersion decides the CockroachDB version."
  type        = string
  default     = "23.0.2"
}
