locals {
  # Ansible group => VM tag
  inventory_groups = {
    k3s_servers = "k3s"
    vault       = "vault"
  }
}

resource "local_file" "ansible_inventory" {
  filename        = "${path.module}/../../../ansible/inventories/lab/hosts.yaml"
  file_permission = "0644"

  content = templatefile("${path.module}/inventory.yaml.tftpl", {
    groups = {
      for group, tag in local.inventory_groups : group => {
        for name, vm in module.vm : name => vm.ip if contains(local.vms[name].tags, tag)
      }
    }
  })
}
