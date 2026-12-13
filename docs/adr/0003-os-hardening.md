# ADR 0003: OS hardening with devsec.hardening

- Status: accepted
- Date: 2026-12-13

## Context

Lab hosts need a security baseline: no root login, keys only, audit logging, security
updates. Debian cloud images get part of this from cloud-init defaults, but that isn't
declared or tested anywhere.

## Decision

- `devsec.hardening.os_hardening` and `devsec.hardening.ssh_hardening` (DevSec Linux
  Baseline), pinned to major version 11.
- Own role `audit_rules` for the auditd rule set (`os_hardening` only installs and
  configures auditd): the upstream STIG rules from `linux-audit/audit-userspace`, vendored
  at the tag matching the Debian package, plus generated rules for setuid/setgid binaries
  and local watches (sshd, AppArmor, k3s config).
- Own role `unattended_upgrades`: security updates only, no automatic reboot.
- Deviation for k3s nodes: `net.ipv4.ip_forward = 1` via `sysctl_overwrite`.
- Rolled out with `serial: 1` and a lock-out check for the Ansible user.

## Alternatives considered

| Option | Why not |
|---|---|
| Own roles only | Fully understood, but misses much of a maintained baseline (sysctls, PAM, permissions). |
| ansible-lockdown CIS roles | Closest to CIS, but very invasive and harder to adapt for Kubernetes nodes. |
| Cloud-init defaults only | Not declared, not testable, no audit rules. |
| Copy the rule samples from `/usr/share/doc` on the host | Not shipped on the Debian cloud image. |

## Consequences

- Broad baseline from a maintained collection; I only own the deviations.
- `ssh_hardening` replaces the whole `sshd_config`; cloud-init drop-ins no longer apply.
- Kubernetes needs `ip_forward = 1`, so CIS scanners report it as a finding on k3s nodes.
- Reboots after kernel updates are rolled out by hand or by playbook, one node at a time.
- Vendored rules must be diffed against upstream when the auditd package version changes.
- `-e 2` (immutable rules) is off in the lab so rules can change without a reboot.
