# Runbook: Homelab CA

Why it is built this way: [ADR 0001](../adr/0001-homelab-ca.md).

## Overview

```
Ruettgers CA (root, RSA 2048, until 2073, offline)
└── Homelab CA (ECDSA P-384, until 2036-12-09)
    │   pathlen:1, nameConstraints: DNS:homelab.home, IP:10.4.52.0/22
    └── Vault intermediate (planned, pathlen:0)
```

- Both CAs live in an Easy-RSA directory on the admin Mac, not on any lab host.
  Root PKI in `pki/`, Homelab CA in `pki-homelab/`.
- Use the bundled `./easyrsa` (3.0.8) only. Easy-RSA 3.2 migrates the PKI layout on first run.
- Both keys are encrypted. Passphrases and backups are in 1Password (vault Homelab).
- Name constraints are enforced by the verifying client, not when signing: the CA will sign
  `evil.home`, but `openssl verify` rejects it with `permitted subtree violation`.

## Dates

| What | Expires | Action |
|---|---|---|
| CRL of the Homelab CA | 2027-06-10 | `gen-crl` before that date (see below) |
| Server certs | 397 days after issue | re-issue, see the host's own runbook |
| Homelab CA | 2036-12-09 | new Homelab CA from 2035 on, overlap for the trust stores |
| Ruettgers CA (root) | 2073-12-09 | – |

## Backup

After every change in the CA directory (new cert, revoke, CRL):

```sh
tar czf ~/ruettgers-ca-$(date +%F).tgz -C <parent dir> ruettgers-ca
op document create ~/ruettgers-ca-$(date +%F).tgz --vault Homelab --title "Ruettgers CA backup $(date +%F)"
rm ~/ruettgers-ca-$(date +%F).tgz
```

Then delete the previous backup document in 1Password.

## Issue a server certificate

The key is created on the target host and never leaves it. Only the CSR comes to the Mac.

1. On the host: key + CSR, CN = FQDN.
2. On the Mac, in the CA directory:

   ```sh
   ./easyrsa --pki-dir=pki-homelab import-req <host>.csr <name>
   ./easyrsa --pki-dir=pki-homelab \
     --subject-alt-name="DNS:<name>.homelab.home,IP:10.4.52.x" \
     sign-req server <name>
   ```

   Without `--subject-alt-name`, Easy-RSA copies the SAN from the CSR. Setting it here means
   the CA decides the names, not the host.

3. Check before deploying:

   ```sh
   openssl x509 -in pki-homelab/issued/<name>.crt -noout -subject -enddate -ext subjectAltName
   openssl verify -CAfile pki/ca.crt -untrusted pki-homelab/ca.crt pki-homelab/issued/<name>.crt
   ```

4. Deploy cert + chain (`issued/<name>.crt` followed by `pki-homelab/ca.crt`) to the host.
5. Backup.

## Revoke a certificate

```sh
./easyrsa --pki-dir=pki-homelab revoke <name>
./easyrsa --pki-dir=pki-homelab gen-crl
```

Then distribute `pki-homelab/crl.pem` where CRLs are checked, and backup.

## Renew the CRL

```sh
./easyrsa --pki-dir=pki-homelab gen-crl
openssl crl -in pki-homelab/crl.pem -noout -nextupdate
```

Update the CRL date in the table above.

## Trust stores

Root and Homelab CA certificates (public) are installed on every lab host by the Ansible role
`base` into `/usr/local/share/ca-certificates/`, followed by `update-ca-certificates`.

## Verify the name constraints

```sh
./easyrsa --pki-dir=pki-homelab build-server-full evil.home nopass
openssl verify -CAfile pki/ca.crt -untrusted pki-homelab/ca.crt pki-homelab/issued/evil.home.crt
# expected: permitted subtree violation
./easyrsa --pki-dir=pki-homelab revoke evil.home
./easyrsa --pki-dir=pki-homelab gen-crl
```

## Open

- [ ] `pki-homelab/vars`: copy of the root `vars` with `EASYRSA_CERT_EXPIRE 397`. Without it,
      server certs get the root's default of 20 years and outlive the Homelab CA.
- [ ] Backup including `pki-homelab/`
- [ ] Root and Homelab CA in the `base` role
