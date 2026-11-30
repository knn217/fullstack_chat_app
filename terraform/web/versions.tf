terraform {
  required_version = ">= 1.9.0"

  required_providers {
    # Stay on the 2.x line (3.x syntax not verified for this config yet).
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.38"
    }
  }
}
