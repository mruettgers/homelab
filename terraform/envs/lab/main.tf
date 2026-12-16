locals {
  node_name = "pve"

  # Pinned, latest is evil most of the time ;-)
  debian_build = "20261209-2687"
  debian_file  = "debian-13-genericcloud-amd64-${local.debian_build}.qcow2"

  # 1Password: Homelab SSH Key (Admin)
  ssh_public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKZBF6WS8FE2CFJB+OgzbZ25pKGNboVLl7T4HUwVeNVR homelab-admin"

  vm_datastore = "ssd-lab"

  network = {
    vlan_id = 52
    prefix  = 22
    gateway = "10.4.55.254"
    dns     = ["10.4.55.254"]
    domain  = "homelab.home"
  }

  vms = {
    "k3s-01" = { vm_id = 150, ip = "10.4.52.50", cores = 2, memory = 4096, disk_size = 30, tags = ["k3s"] }
    "k3s-02" = { vm_id = 151, ip = "10.4.52.51", cores = 2, memory = 4096, disk_size = 30, tags = ["k3s"] }
    "k3s-03" = { vm_id = 152, ip = "10.4.52.52", cores = 2, memory = 4096, disk_size = 30, tags = ["k3s"] }
    # OpenBao PKCS#11 plugin binary needs x86-64-v3
    "vault-01" = { vm_id = 141, ip = "10.4.52.41", cores = 1, memory = 1024, disk_size = 10, tags = ["vault"], cpu_type = "x86-64-v3" }
  }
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

module "vm" {
  source   = "../../modules/vm"
  for_each = local.vms

  name      = each.key
  vm_id     = each.value.vm_id
  node_name = local.node_name
  tags      = concat(["lab", "terraform"], each.value.tags)

  cores     = each.value.cores
  cpu_type  = try(each.value.cpu_type, "x86-64-v2-AES")
  memory    = each.value.memory
  disk_size = each.value.disk_size

  datastore_id = local.vm_datastore
  image_id     = proxmox_download_file.debian_13.id

  vlan_id      = local.network.vlan_id
  ipv4_address = "${each.value.ip}/${local.network.prefix}"
  ipv4_gateway = local.network.gateway
  dns_servers  = local.network.dns
  dns_domain   = local.network.domain

  ssh_public_key = local.ssh_public_key
}
