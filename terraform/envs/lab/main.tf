locals {
  node_name = "pve"

  # Pinned, latest is evil most of the time ;-)
  debian_build = "20261209-2687"
  debian_file  = "debian-13-genericcloud-amd64-${local.debian_build}.qcow2"

  # 1Password: Homelab SSH Key (Admin)
  ssh_public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKZBF6WS8FE2CFJB+OgzbZ25pKGNboVLl7T4HUwVeNVR homelab-admin"
}

resource "proxmox_download_file" "debian_13" {
  node_name    = local.node_name
  datastore_id = "local"
  content_type = "import"

  url       = "https://cloud.debian.org/images/cloud/trixie/${local.debian_build}/${local.debian_file}"
  file_name = local.debian_file

  checksum           = "5edd7292735159fc16780bd3a4316e35a3efd1cfd0bf4f8696ebb59142c764d793a4b274bbae704c7cf63b8de8dc8bff03ac8ec2c4f6e1d5e7bd0d13607afb9b"
  checksum_algorithm = "sha512"
}

resource "proxmox_virtual_environment_vm" "k3s_01" {
  name      = "k3s-01"
  node_name = local.node_name
  vm_id     = 150
  tags      = ["k3s", "lab", "terraform"]

  # No guest agent in the image yet
  agent {
    enabled = false
  }
  stop_on_destroy = true

  operating_system {
    type = "l26"
  }

  cpu {
    cores = 2
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 4096
  }

  scsi_hardware = "virtio-scsi-single"

  disk {
    datastore_id = "ssd-lab"
    import_from  = proxmox_download_file.debian_13.id
    interface    = "scsi0"
    size         = 30
    discard      = "on"
    ssd          = true
    iothread     = true
  }

  network_device {
    bridge  = "vmbr0"
    vlan_id = 52
  }

  # Debian cloud images log to ttyS0
  serial_device {}

  initialization {
    datastore_id = "ssd-lab"

    ip_config {
      ipv4 {
        address = "10.4.52.50/22"
        gateway = "10.4.55.254"
      }
    }

    dns {
      domain  = "homelab.home"
      servers = ["10.4.55.254"]
    }

    user_account {
      username = "debian"
      keys     = [local.ssh_public_key]
    }
  }
}
