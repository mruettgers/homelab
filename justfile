set shell := ["bash", "-euo", "pipefail", "-c"]

envs := "terraform/envs"
platforms := "-platform=darwin_arm64 -platform=linux_amd64"

default:
    @just --list

# Format all Terraform code
tf-fmt:
    terraform fmt -recursive terraform

# Fail on unformatted code
tf-fmt-check:
    terraform fmt -recursive -check -diff terraform

tf-init env="lab":
    terraform -chdir={{envs}}/{{env}} init

tf-validate env="lab":
    terraform -chdir={{envs}}/{{env}} validate

tf-plan env="lab": tf-fmt-check (tf-validate env)
    terraform -chdir={{envs}}/{{env}} plan

# Shows the plan and asks for confirmation before applying
tf-apply env="lab": tf-fmt-check (tf-validate env)
    terraform -chdir={{envs}}/{{env}} apply

# Show all outputs, or one by name: just tf-output lab vms
tf-output env="lab" name="":
    terraform -chdir={{envs}}/{{env}} output {{name}}

# Record provider hashes for all platforms, after adding or upgrading providers
tf-providers-lock:
    for env in {{envs}}/*/; do \
      echo "== $env"; \
      terraform -chdir="$env" providers lock {{platforms}}; \
    done
