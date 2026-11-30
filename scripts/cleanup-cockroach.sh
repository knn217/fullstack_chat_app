#!/usr/bin/env bash
# Remove everything created locally: the cluster (and with it CockroachDB and the web
# server), the local certs and the local Terraform state.
set -euo pipefail

k3d cluster delete ci
rm -rf certs
rm -f terraform/workloads/terraform.tfstate terraform/workloads/terraform.tfstate.backup terraform/workloads/tfplan
