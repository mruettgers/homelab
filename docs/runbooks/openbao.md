# Runbook: OpenBao

Why it is built this way: [ADR 0004](../adr/0004-openbao.md).

## Overview

- OpenBao on `vault-01` (`vault.homelab.home`, `10.4.52.41`), Raft storage, single node.
- Auto-unseal via the PKCS#11 KMS plugin against a SoftHSM2 token on the same host.
- Installed and configured by the Ansible roles `softhsm` and `openbao`. Token, seal key,
  TLS certificate and init are manual.
- `vault-01` runs with CPU type `x86-64-v3`: the PKCS#11 plugin binary (v0.4.0, asset
  `linux_amd64_v1`) is marked as needing x86-64-v3 and won't start on v2 ("CPU ISA level is
  lower than required", exit 127).

## HSM token

| Item | Value |
|---|---|
| Token label | `openbao` |
| Seal key | `openbao-seal`, ID `01`, AES-256 |
| Library | `/usr/lib/softhsm/libsofthsm2.so` |
| Token files | `/var/lib/softhsm/tokens/`, owned by `openbao` |
| PINs | 1Password: `Homelab SoftHSM openbao` (user), `Homelab SoftHSM openbao SO` |

Create token and key as the `openbao` user with `umask 077`, so only it can read the token
files (SoftHSM2 2.6 has no `objectstore.umask`, the process umask decides):

```bash
M=/usr/lib/softhsm/libsofthsm2.so
sudo -u openbao sh -c 'umask 077; softhsm2-util --init-token --free --label openbao'
sudo -u openbao sh -c "umask 077; pkcs11-tool --module $M --token-label openbao --login \
  --keygen --key-type AES:32 --label openbao-seal --id 01 --sensitive"
sudo -u openbao pkcs11-tool --module $M --token-label openbao --login --list-objects
sudo ls -laR /var/lib/softhsm/tokens/    # token dir 0700, files 0600, owner openbao
```

Expected `Access`: `sensitive, always sensitive, never extractable, local`. The warning
`CKR_ATTRIBUTE_SENSITIVE` when reading `VALUE` is the token refusing to export the key.

### Known deviation: key usage

`pkcs11-tool` with SoftHSM2 sets all usage flags on AES keys (`encrypt, decrypt, sign,
verify, wrap, unwrap`); `--usage-decrypt` is ignored for secret keys. The seal only needs
`encrypt` and `decrypt`. Restricting it needs a custom key template (e.g. PyKCS11).

Accepted for the lab: the token holds no other keys, so `wrap`/`unwrap` gain nothing, and
anyone who can use the key with the PIN can already decrypt the OpenBao root key. With a real
HSM, set usage via the key template or policy at generation.

## TLS

| What | Value |
|---|---|
| Key and CSR | created on `vault-01` by the role, `/opt/openbao/tls/`; the key never leaves the host |
| Certificate | `ansible/inventories/lab/files/certs/vault.homelab.home.pem`: leaf + Homelab CA |
| Expires | 2028-01-16 (issued 2026-12-15, 397 days) |

Renewal: run the role (fetches the CSR to `ansible/csr/`), `import-req` + `sign-req server` in
`pki-homelab` (see the [CA runbook](homelab-ca.md)), replace the `.pem`, run the role again.

## Backup

The token is required to unseal. Recovery keys don't unseal: **without the token backup the
OpenBao data is lost.**

- Token directory as tar in 1Password, after every change to the token:
  `Homelab SoftHSM tokens vault-01 <date>`. Objects in it are encrypted with the PIN.
- Delete older token backups once a new key has been generated.
