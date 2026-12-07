# Deploys, servers and backups

For Rails apps deployed with Kamal to our own servers, with SQLite replicated by Litestream.

## Backups survive a compromised server

The server holds the backup credentials, so whoever takes the server can also delete the backups unless the
storage refuses it. Litestream needs to delete (compaction, retention), so give it write keys and let the
bucket hold deleted data back:

- **S3:** turn on versioning and expire *noncurrent* versions after the restore window (30 days), plus expired delete markers and incomplete
  multipart uploads. The server's
  IAM user gets only `s3:GetObject`, `s3:PutObject`, `s3:DeleteObject` and `s3:ListBucket` on that bucket: never
  `s3:DeleteObjectVersion`, `s3:PutBucketVersioning`, `s3:PutLifecycleConfiguration` or `s3:PutBucketPolicy`.
  A delete from the server then leaves a recoverable version. Check every other IAM user whose keys sit on the
  server too, or deny those actions on the bucket policy for all but the admin.
- **Cloudflare R2** has no versioning: add a bucket lock rule (14 days) and set Litestream's `retention` to the
  lock plus a snapshot interval plus two days (`408h` with `snapshot-interval: 24h`), so its hourly retention pass
  doesn't reach a locked file. Litestream 0.3 rewrites an idle database's snapshot under the same key, which the
  lock refuses: that error is harmless noise. Give the server a bucket-scoped Object Read & Write token, never an
  admin one; the lock is managed from the Cloudflare dashboard or API, which those keys can't reach.

Restore from the replica now and then (a restore drill script, or `litestream restore` onto a scratch path):
an untested backup isn't one.

## Server access

- Reach servers over Tailscale SSH by their tailnet names (`servers: [app-prod]`), with no SSH keys or
  `~/.ssh/config` entries. Public port 22 stays closed; the provider's web console is the break-glass path.
- Kamal logs in as a `deploy` user in the `docker` group (`ssh: user: deploy`), which owns `~/.kamal`. Root logins
  take a Tailscale `check` (a browser login every 12 hours) and push an alert. A docker-group user can still
  become root through a container, so this guards against slips, not a determined attacker: the protection
  that matters is who can reach the server at all (the tailnet's grants).
- Production secrets live in one 1Password vault and `bin/prod-env` pulls them before a deploy, so any machine
  with Tailscale and 1Password can deploy. New secrets go into the vault, never only into a local file.
- Servers patch themselves (Ubuntu unattended-upgrades with a 4am reboot when needed; OpenBSD `syspatch` and
  `pkg_add -u` daily). Kamal containers use `restart: unless-stopped`, so they return after a reboot.
