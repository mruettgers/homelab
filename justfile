set shell := ["bash", "-euo", "pipefail", "-c"]

envs := "terraform/envs"
platforms := "-platform=darwin_arm64 -platform=linux_amd64"

default:
    @just --list

# Format all Terraform code
tf-fmt:
    terraform fmt -recursive terraform

# Fail on unformatted code (CI)
tf-fmt-check:
    terraform fmt -recursive -check -diff terraform

tf-init env="lab":
    terraform -chdir={{envs}}/{{env}} init

tf-validate env="lab":
    terraform -chdir={{envs}}/{{env}} validate

# Write a saved plan to <env>/tfplan
tf-plan env="lab": tf-fmt-check (tf-validate env)
    terraform -chdir={{envs}}/{{env}} plan -out=tfplan

# Apply exactly the saved plan, then remove it
tf-apply env="lab":
    terraform -chdir={{envs}}/{{env}} apply tfplan
    rm {{envs}}/{{env}}/tfplan

# Record provider hashes for all platforms, after adding or upgrading providers
tf-providers-lock:
    for env in {{envs}}/*/; do \
      echo "== $env"; \
      terraform -chdir="$env" providers lock {{platforms}}; \
    done
