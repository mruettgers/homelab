# ADR 0001: Name-constrained Homelab CA under the existing offline root

- Status: accepted
- Date: 2026-12-12

## Context

Lab services need TLS: RustFS (Terraform state), Vault, later cert-manager in Kubernetes. Their
names live under `homelab.home`, which is not a public domain, so Let's Encrypt is not an
option.

An offline root, "Ruettgers CA", already exists and is trusted by my devices for `*.home`
services. Lab hosts are rebuilt often and are where I break things on purpose, so a lab CA key
must be treated as more exposed than the root. If it leaks, it must not be able to issue
certificates for anything outside the lab.

## Decision

- A sub-CA "Homelab CA", signed by the existing root.
- Extensions, all critical:
  - `basicConstraints = CA:TRUE, pathlen:1`: exactly one more CA level below it (the Vault
    intermediate).
  - `keyUsage = keyCertSign, cRLSign`
  - `nameConstraints`: permitted `DNS:homelab.home` and `IP:10.4.52.0/22` (lab VLAN) only.
- ECDSA P-384, valid 10 years (until 2036-12-09).
- Managed with Easy-RSA, offline on the admin Mac, keys encrypted, passphrases and backups in
  1Password.
- Host keys are generated on the host. Only CSRs come to the CA, and the CA sets the SAN.
- Server certificates: 397 days.
- Short-lived, automated certificates come later from a Vault PKI intermediate signed by the
  Homelab CA.

## Alternatives considered

| Option | Why not |
|---|---|
| Sign lab certs with the root directly | No limit on what a lab cert can claim, and the root key would be used often. |
| A separate root just for the lab | Complete isolation, but a second root to distribute to every client. Name constraints give the same isolation with the trust I already have. |
| Vault PKI as the root | Vault needs a TLS certificate itself (chicken and egg), and the root key would be online. |
| CA on the router / OPNsense | CA keys end up in the device config and its backups, on an always-online box. |
| Let's Encrypt (DNS-01) | Needs public names; every internal hostname would show up in CT logs. Used for the public `homelab-srv01` instead. |
| step-ca (online CA with ACME) | Good fit for automation, but one more service to run and secure. The Vault intermediate covers automation. |

## Consequences

- A compromised Homelab CA key can only issue certificates for `homelab.home` and the lab
  VLAN. Verified: a certificate for `evil.home` fails `openssl verify` with
  `permitted subtree violation`.
- The constraint is enforced by the client, not when signing. Because the extension is
  critical, clients that don't understand it must reject the certificate instead of ignoring
  it.
- The root stays offline and is only used to sign or replace the Homelab CA.
- Issuing is manual until the Vault intermediate exists. Acceptable for a handful of
  infrastructure certs (RustFS, Vault).
- The CRL has to be renewed by hand before it expires (see the runbook).
- Known debt:
  - The root is RSA 2048. For a new long-lived root I'd use RSA ≥ 3072 or ECDSA (BSI
    TR-02102 recommends ≥ 3000 bits). Replacing the root is out of scope here.
  - Easy-RSA 3.0.8 (2020) is kept because 3.2 migrates the PKI layout. Upgrade separately,
    on a copy first.

Operations: [runbook](../runbooks/homelab-ca.md).
