output "vms" {
  description = "Lab VMs with Proxmox ID and IP"
  value = {
    for name, vm in module.vm : name => {
      vm_id = vm.vm_id
      ip    = vm.ip
    }
  }
}
