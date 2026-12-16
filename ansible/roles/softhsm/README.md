# softhsm

Installs SoftHSM2 and `pkcs11-tool`, writes the SoftHSM2 config and prepares the token
directory. It does not create tokens or keys: PINs and key material are set up by hand.

- Tokens are created by the service user that uses them. SoftHSM2 2.6 has no
  `objectstore.umask`, so file modes follow the creating process's umask: create tokens with
  `umask 077`. The token directory (`1770`, group `softhsm`) keeps everyone else out.
- The service role adds its user to `softhsm_group`.
- SoftHSM2 is a library, not a network service: every process that opens a token runs on
  this host.
