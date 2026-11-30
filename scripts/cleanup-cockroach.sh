#!/usr/bin/env bash
# Remove everything created locally: the cluster (and with it CockroachDB and the web
# server), the local certs and the local Terraform state of every stage.
set -euo pipefail

k3d cluster delete ci
rm -rf certs
rm -f terraform/*/terraform.tfstate terraform/*/terraform.tfstate.backup terraform/*/tfplan
