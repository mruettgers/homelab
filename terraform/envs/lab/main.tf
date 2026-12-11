locals {
  node_name = "pve"

  # Pinned, latest is evil most of the time ;-)
  debian_build = "20261209-2687"
  debian_file  = "debian-13-genericcloud-amd64-${local.debian_build}.qcow2"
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
