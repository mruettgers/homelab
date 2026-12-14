# ADR 0004: OpenBao as secret store

- Status: accepted
- Date: 2026-12-14

## Context

The lab needs a secret store whose root key is protected by an HSM via PKCS#11. Vault
Community Edition only supports cloud KMS for auto-unseal; the PKCS#11 seal is Enterprise-only.

## Decision

- OpenBao on `vault-01`, single node with Raft storage.
- Auto-unseal via the PKCS#11 KMS plugin against SoftHSM2 on the same host.
- The k3s secrets in etcd are encrypted via KMS v2: OpenBao Transit holds the KEK that wraps
  the DEKs. Chain: HSM → OpenBao root key → Transit KEK → DEKs → etcd.
- Host and DNS names stay `vault-01` / `vault.homelab.home`.

## Alternatives considered

| Option | Why not |
|---|---|
| Vault Enterprise | Licence. |
| Vault CE with cloud KMS seal | Static cloud credentials on the VM, and a cloud dependency for unsealing. |

## Consequences

- API-compatible with Vault (KV, Transit, PKI, Kubernetes auth); smaller ecosystem.
- The seal is an external plugin since OpenBao 2.7, pinned and verified like the package.
- `vault-01` is a single point of failure: once KMS v2 is active, a k3s API server that
  restarts while OpenBao is down or sealed can't decrypt secrets. Tolerated for the lab; the
  fix is OpenBao HA with a shared network HSM.
- SoftHSM2 PIN and token files sit on the same disk, so the HSM protects less than a real one.
  Also tolerated for the lab.
