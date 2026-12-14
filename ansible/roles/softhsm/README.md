# softhsm

Installs SoftHSM2 and `pkcs11-tool`, writes the SoftHSM2 config and prepares the token
directory. It does not create tokens or keys: PINs and key material are set up by hand.

- Tokens are created by the service user that uses them (`objectstore.umask = 0077`), so only
  that user can read the token files.
- The service role adds its user to `softhsm_group`.
- SoftHSM2 is a library, not a network service: every process that opens a token runs on
  this host.
