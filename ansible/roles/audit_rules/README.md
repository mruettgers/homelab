# audit_rules

auditd rule set for Debian 13, based on the upstream STIG rules. auditd itself is installed
and configured by `devsec.hardening.os_hardening`.

| File in `/etc/audit/rules.d/` | Source |
|---|---|
| `10-base-config`, `11-loginuid`, `43-module-load` | [audit-userspace v4.0.2 `rules/`](https://github.com/linux-audit/audit-userspace/tree/v4.0.2/rules), unchanged |
| `30-stig` | same, without the NetworkManager and SELinux rules |
| `31-privileged` | generated: setuid/setgid binaries under `/usr` |
| `70-local` | generated: AppArmor, network config, sshd, `audit_rules_extra_watches` |
| `99-finalize` | `-e 2` if `audit_rules_immutable` |

- v4.0.2 matches the Debian 13 package (`auditd 1:4.0.2`). On a package upgrade, diff
  against the matching upstream tag.
- Watch paths missing on the host are skipped. Paths created later (k3s config on a new
  node) are picked up on the next run.
