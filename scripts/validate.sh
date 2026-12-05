#!/usr/bin/env bash
# Runs terraform fmt and validate for every example inside the official
# hashicorp/terraform image, so no local Terraform install is needed.
set -euo pipefail

IMAGE="${TERRAFORM_IMAGE:-hashicorp/terraform:latest}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

run() {
  docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -e TF_IN_AUTOMATION=1 \
    -v "$ROOT":/w -w "/w/$1" "$IMAGE" "${@:2}"
}

run . fmt -recursive -check
for example in "$ROOT"/examples/*/; do
  dir="examples/$(basename "$example")"
  echo "==> $dir"
  run "$dir" init -backend=false -input=false -no-color > /dev/null
  run "$dir" validate -no-color
done
