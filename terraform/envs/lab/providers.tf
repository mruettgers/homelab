terraform {
  required_version = ">= 1.10"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.125.2"
    }
  }
}

# Endpoint and API token are read from the environment (.envrc):
# PROXMOX_VE_ENDPOINT, PROXMOX_VE_API_TOKEN, PROXMOX_VE_INSECURE (self-signed cert)
provider "proxmox" {
  ssh {
    agent    = true
    username = "root"
  }
}
