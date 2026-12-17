# Architecture

Current state of the lab. Decisions and their reasons are in [docs/adr](adr/). The home
network around it (all zones, switches, the router cascade, VPN) is described in
[home-infrastructure](https://github.com/mruettgers/home-infrastructure/blob/main/docs/network.md).

## Overview

```
                        Internet
                           │
                 router-e1 (OpenWrt, upstream site, first NAT)
                           │ transit VLAN 132 (through the core switch)
                 net-router-01 (OpenWrt)
                 routing, firewall zones, dnsmasq (DHCP + DNS)
                           │ trunk (all VLANs tagged)
                 net-switch-01 (UniFi Switch 24, core)
                           │ VLAN 1 untagged, others tagged (incl. 36, 52)
                 net-ap-05 (OpenWrt, DSA bridge VLAN filtering)
                           │ lan2: VLAN 1 untagged, 36 + 52 tagged
        ┌──────────────────┴───────────────────────────┐
        │ svc-pve-01 (Proxmox VE 9, single node)        │
        │ vmbr0: VLAN-aware, bridge-vids 36 52          │
        │                                               │
        │ host IP 10.4.1.101 ─── VLAN 1 (management)    │
        │                                               │
        │ VLAN 52 (lab) ──┬── vault-01   10.4.52.41     │
        │                 ├── k3s-01     10.4.52.50     │
        │                 ├── k3s-02     10.4.52.51     │
        │                 └── k3s-03     10.4.52.52     │
        └───────────────────────────────────────────────┘
```

## Networks

| Network | VLAN | Subnet | Gateway / DNS | Purpose |
|---|---|---|---|---|
| management | 1 | `10.4.0.0/22` | `10.4.3.254` | Hypervisor and network gear |
| lab | 52 | `10.4.52.0/22` | `10.4.55.254` | Everything the lab builds and breaks |

Convention: VLAN ID = third octet of the /22, gateway = `.254` of the last /24.
IPv4 only.

## Lab IP plan (`10.4.52.0/22`)

| Range | Use |
|---|---|
| `.1–.30` | DHCP (test containers, throwaway VMs) |
| `.40–.49` | Lab infrastructure: `.40` RustFS (planned), `.41` Vault, `.42` reserved for a k3s API VIP |
| `.50–.52` | k3s nodes |
| `.53–.54` | NixOS (planned) |
| `.55` | OpenShift SNO (planned) |

Static addresses come from Terraform (`terraform/envs/lab`), not from DHCP reservations.
`vm_id` follows the last octet (`.50` → 150, `.41` → 141).

## DNS

dnsmasq on the router, domain `home`. Lab names live under `homelab.home`, the only names the
[Homelab CA](adr/0001-homelab-ca.md) may sign.

| Name | Address |
|---|---|
| `svc-pve-01.home` | `10.4.1.101` |
| `vault.homelab.home` | `10.4.52.41` |
| `k3s-01..03.homelab.home` | `10.4.52.50–.52` |
| `k3s.homelab.home` | all three k3s nodes (round robin, no health check) |

## Firewall (router)

Zone `lab`: input and forward `REJECT`, output `ACCEPT`. Default deny between zones; only
these paths are open:

| From → To | Allowed | Why |
|---|---|---|
| lab → router | DHCP, DNS, ping | Basic services |
| lab → wan | yes | Packages, images |
| lab → management, home, other zones | **no** | A compromised lab host can't reach the hypervisor or my devices |
| home → lab | yes | Admin: SSH, Ansible, kubectl, Vault |
| VPN → lab | yes | Remote admin |
| home → management | yes | Proxmox UI and API (Terraform) |

Test after every network change, from a lab VM: `ping 10.4.1.101` and
`curl -k https://10.4.1.101:8006` must both fail.

## Proxmox

- Single node, storage `ssd-lab` (LVM-thin on NVMe) for lab VMs, `local` for images and
  snippets.
- Terraform uses an API token with a custom role (no `Sys.*` admin rights) plus SSH via the
  1Password agent for file uploads.
- `bridge-vids` lists only the VLANs the switch port carries: a guest with any other tag gets
  no network instead of landing somewhere unexpected.

## Not as code yet

- Router and AP configuration (uci by hand, logged).
- DNS records on the router.
