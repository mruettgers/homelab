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

# Install collections from requirements.yml (ansible-lint has its own venv and needs them too)
ans-deps:
    cd ansible && ansible-galaxy collection install -r requirements.yml -p collections

ans-ping env="lab":
    cd ansible && ansible all -i inventories/{{env}} -m ping

# Extra args are passed through, e.g. just ans-site lab --check --diff --limit k3s-01
ans-site env="lab" *args:
    cd ansible && ansible-playbook -i inventories/{{env}} site.yml {{args}}

# Run a single playbook from playbooks/, e.g. just ans-play base lab --check
ans-play playbook env="lab" *args:
    cd ansible && ansible-playbook -i inventories/{{env}} playbooks/{{playbook}}.yml {{args}}

# Read-only checks, e.g. just ans-verify lab --tags psa
ans-verify env="lab" *args:
    cd ansible && ansible-playbook -i inventories/{{env}} playbooks/verify.yml {{args}}

# Lint needs no hosts: allow the missing default inventory
ans-lint:
    cd ansible && ANSIBLE_INVENTORY_UNPARSED_FAILED=false ansible-lint
