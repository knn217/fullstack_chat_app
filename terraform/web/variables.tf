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

variable "web_image" {
  description = "Image already imported into the cluster with k3d image import."
  type        = string
  default     = "dx_web_server_img:latest"
}
