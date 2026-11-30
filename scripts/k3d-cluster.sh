#!/usr/bin/env bash
# Creates the local k3d cluster used by CI and local development. Needs: docker, k3d.
# What runs inside it is deployed by Terraform (terraform/workloads).
set -euo pipefail

SCRIPTDIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

# Cluster shape (nodes, published ports, disabled k3s add-ons) lives in k3d/ci.yaml.
# NOTE: port mappings are fixed at cluster creation; an existing "ci" cluster
# created with a different config must be deleted first (k3d cluster delete ci).
k3d cluster get ci >/dev/null 2>&1 || k3d cluster create --config "$SCRIPTDIR/../k3d/ci.yaml"
