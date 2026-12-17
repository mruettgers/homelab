# homelab

My lab for platform engineering and security: a small Proxmox host running a hardened k3s
cluster and OpenBao, built entirely from code. It's where I try things out, break them on
purpose and write down what I learn.

**Stack:** Proxmox VE · Terraform (bpg/proxmox) · Ansible · Debian 13 · k3s · OpenBao ·
SoftHSM2 · OpenWrt

## Overview

```mermaid
flowchart TB
    internet((Internet))
    admin["Admin workstation<br/>home network / VPN"]
    router["net-router-01 · OpenWrt<br/>firewall zones, DHCP, DNS"]

    subgraph pve["svc-pve-01 · Proxmox VE 9"]
        subgraph mgmt["VLAN 1 · management"]
            host["Proxmox host<br/>API + UI"]
        end
        subgraph lab["VLAN 52 · lab"]
            vault["vault-01<br/>OpenBao + SoftHSM2"]
            subgraph k3s["k3s · embedded etcd"]
                k1["k3s-01"]
                k2["k3s-02"]
                k3["k3s-03"]
            end
        end
    end

    router --- internet
    admin -->|Terraform| host
    admin -->|SSH, Ansible, kubectl, bao| lab
    lab -->|internet only| router
    k1 <-.->|WireGuard| k2 <-.->|WireGuard| k3
```

- The lab has its own VLAN and firewall zone. It can reach the internet, but not the
  hypervisor or any other part of my network ([ADR 0002](docs/adr/0002-lab-network.md)).
- Every VM has a static IP from Terraform and a name under `homelab.home`.
- The rest of my home network (all zones, the router cascade, VPN) and the services the lab
  will report to are described in
  [home-infrastructure](https://github.com/mruettgers/home-infrastructure).

Details: [architecture](docs/architecture.md).

## How it's built

```mermaid
flowchart LR
    tf["Terraform<br/>terraform/envs/lab"]
    pve["Proxmox<br/>VMs from a pinned<br/>Debian 13 cloud image"]
    inv["Ansible inventory<br/>(generated)"]
    site["ansible-playbook site.yml"]
    verify["verify.yml<br/>read-only checks"]

    tf --> pve
    tf --> inv --> site
    site --> base["base"] --> hard["hardening"] --> k3s["k3s"] --> bao["openbao"]
    site -.-> verify
```

1. **Terraform** creates the VMs and writes the Ansible inventory, grouped by VM tags.
2. **Ansible** applies, in this order: a base system, OS hardening, the k3s cluster and
   OpenBao.
3. **verify.yml** checks how the hosts actually behave, not just their config: sshd, auditd,
   Pod Security admission, etcd health, secrets encryption, WireGuard.

## Security

```mermaid
flowchart TB
    subgraph pki["TLS trust"]
        root["Ruettgers CA<br/>offline root"]
        hca["Homelab CA<br/>name-constrained to homelab.home<br/>and the lab VLAN"]
        leaf["Server certificates<br/>e.g. vault.homelab.home"]
        int["OpenBao PKI intermediate<br/>(planned)"]
        root --> hca --> leaf
        hca -.-> int
    end

    subgraph keys["Key hierarchy"]
        hsm["SoftHSM2 token<br/>PKCS#11"]
        rk["OpenBao root key"]
        kek["Transit KEK<br/>(planned)"]
        etcd["k3s secrets in etcd<br/>via KMS v2 (planned)"]
        hsm -->|auto-unseal| rk -.-> kek -.-> etcd
    end
```

- **Name-constrained CA:** if the lab CA key leaks, the attacker can only issue certificates
  for the lab ([ADR 0001](docs/adr/0001-homelab-ca.md)).
- **OS baseline:** DevSec hardening and a STIG-based auditd rule set. SSH allows keys only,
  and security updates install automatically ([ADR 0003](docs/adr/0003-os-hardening.md)).
- **k3s along the CIS hardening guide:** Pod Security `restricted` by default, encrypted
  secrets, an API audit log, and WireGuard between nodes.
- **OpenBao** instead of Vault, because of the PKCS#11 seal ([ADR 0004](docs/adr/0004-openbao.md)).
- **Supply chain:** every download is pinned, with a version and a sha256 checksum.
- **Rollouts:** one host at a time, so a bad change never takes down etcd quorum.

The ADRs also list known weaknesses, for example the single node and SoftHSM2 on the same
disk as OpenBao's data.

## Repository layout

```
terraform/
  envs/lab/          VMs, image, generated Ansible inventory
  modules/vm/        Proxmox VM with cloud-init
ansible/
  inventories/lab/   group_vars, signed certs (hosts.yaml is generated)
  playbooks/         base, hardening, k3s, openbao, verify
  roles/             base, audit_rules, unattended_upgrades, k3s, softhsm, openbao
docs/
  architecture.md    networks, IP plan, DNS, firewall
  adr/               architecture decision records
  runbooks/          CA and OpenBao operations
justfile             entry points for Terraform and Ansible
```

## Usage

This repo documents my own environment. It isn't a turnkey installer: the IPs, VLANs and
1Password items are mine. The workflow looks like this:

```sh
just tf-plan          # fmt check, validate, plan
just tf-apply         # creates VMs and the Ansible inventory
just ans-deps         # Ansible collections
just ans-site lab     # everything; or: just ans-play k3s lab
just ans-verify lab   # read-only checks
just ans-lint
```

Tools: Terraform, Ansible, ansible-lint, [just](https://github.com/casey/just),
[direnv](https://direnv.net), and the 1Password CLI for secrets. No secret is stored in this
repo.

## Roadmap

- [ ] RustFS as an S3 backend for the Terraform state
- [ ] Flux for platform components, set up by hand (no bootstrap, no image automation); a
  separate namespace stays kubectl-only. Order below: storage, secrets, monitoring
- [ ] Persistent storage for k3s workloads
- [ ] Workload secrets from OpenBao via Kubernetes auth, no secrets in Git
- [ ] Monitoring via the existing Grafana, VictoriaMetrics and VictoriaLogs in the services
  network ([home-infrastructure](https://github.com/mruettgers/home-infrastructure/blob/main/docs/services.md#monitoring)): metrics to VictoriaMetrics, logs to VictoriaLogs, dashboards and alerting in Grafana;
  needs a narrow firewall rule from the lab zone to the services network
- [ ] OpenBao PKI intermediate and cert-manager in k3s
- [ ] k3s secrets encryption via KMS v2 and OpenBao Transit
- [ ] Break & fix exercises with postmortems in `docs/postmortems/`
