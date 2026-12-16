# openbao

Installs OpenBao and the PKCS#11 KMS plugin (both pinned by sha256), creates the TLS key and
CSR on the host, writes the config with Raft storage, PKCS#11 seal and a file audit device.

Manual steps, in this order:

1. Run the role once: package, plugin, TLS key and CSR. The CSR lands in `ansible/csr/`.
2. Create the SoftHSM2 token and the seal key as the `openbao` user (see the `softhsm` role).
3. Sign the CSR with the Homelab CA, save leaf + Homelab CA as `openbao_tls_cert_src`.
4. Set `openbao_start: true` in `group_vars/vault.yml`, run the role again: it installs the
   certificate and the PIN, then starts OpenBao.
5. `bao operator init` with recovery shares.
