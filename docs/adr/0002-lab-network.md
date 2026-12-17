# ADR 0002: Lab in its own VLAN, hypervisor in the management network

- Status: accepted
- Date: 2026-12-12

## Context

The lab runs things I build, break on purpose (break & fix incidents) and expose to the
internet for downloads. My home network already has zones per purpose (home, IoT, services,
management, …) on an OpenWrt router
([home-infrastructure](https://github.com/mruettgers/home-infrastructure/blob/main/docs/network.md#zones)).

Until 2026-12-12 the Proxmox host sat untagged in the IoT VLAN, so the hypervisor's management
interface shared a network with the devices I trust least.

## Decision

1. **Own VLAN and firewall zone for the lab** (VLAN 52, `10.4.52.0/22`, zone `lab`):
   - lab → wan only. No path from the lab to home, IoT, services or management.
   - home and VPN → lab for administration.
   - Router services for the lab: DHCP, DNS, ping. Everything else on the router is rejected.
2. **Hypervisor in the management VLAN** (VLAN 1, `10.4.1.101`). Only the host IP is untagged
   there; guests are always tagged. `bridge-vids` on `vmbr0` lists only the VLANs the port
   carries.
3. **Static IPs from Terraform** with a fixed IP plan (infrastructure `.40–.49`, nodes from
   `.50`), DHCP `.1–.30` only for throwaway machines.
4. **DNS on the router** (dnsmasq), lab names under `homelab.home`.
5. IPv4 only.

## Alternatives considered

| Option | Why not |
|---|---|
| Lab VMs in the home or IoT network | Break & fix and test workloads next to my own devices; no control over what the lab can reach. |
| Proxmox SDN / NAT bridge only on the host | Isolation without the router, but a second place for firewall rules, and lab services aren't reachable from home without port forwards. |
| Separate physical network / switch | Same isolation as a VLAN, more hardware, no benefit at this size. |
| DHCP reservations instead of static IPs | The address would live on the router, not in the code that creates the VM. |
| Own DNS server in the lab (CoreDNS, PowerDNS) | One more service to run before anything else works. The router already serves DNS for every zone. |
| Hypervisor stays in IoT, firewall rules only | Possible, but the management interface would still share a broadcast domain with IoT devices. |

## Consequences

- A compromised lab host can reach the internet but not the hypervisor or my devices.
  The test (ping and HTTPS from a lab VM to the hypervisor must fail) is in the
  [architecture](../architecture.md) doc.
- The lab network is a realistic target for incidents: firewall, DNS and routing problems can
  be simulated without affecting the rest of the house.
- Admin access needs to come from home or VPN. Lab hosts can't pull from services in other
  zones (e.g. NTP or a registry there); they use the internet or lab-internal services.
- The migration of the host to VLAN 1 needed `tag=36` on the two non-lab guests that stay in
  IoT, `36` added to `bridge-vids`, and the port changed to VLAN 1 untagged.
- Known debt:
  - Router and AP config is changed by hand with uci (logged, not as code).
  - `k3s.homelab.home` is DNS round robin without health checks. A VIP (kube-vip, `.42`) is
    the fix if a node outage becomes a problem.
  - Single Proxmox node: no HA for the hypervisor itself.

Overview: [architecture](../architecture.md).
