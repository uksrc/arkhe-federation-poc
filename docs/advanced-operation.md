# Advanced federation — deployment and operation

## Configuration

Run commands from the repository root in Bash. Docker Compose, jq, curl, openssl and standard shell utilities are required. The deployment consists of two minters, two resolvers and two PostgreSQL services with project-scoped named volumes.

| Environment | Project | Sol mint/resolve | Terra mint/resolve |
|---|---|---|---|
| Original defaults | arkhe-federation-poc | 8257/8258 | 8357/8358 |
| .env (experimental) | arkhe-federation-experimental | 8657/8658 | 8757/8758 |
| .env.clean-test | arkhe-federation-advanced-clean | 8857/8858 | 8957/8958 |

All host bindings are loopback in this PoC. Use distinct database passwords and keep environment files and credentials outside version control. `.env.example` contains placeholders and defaults, not live secrets. Shell-exported Compose variables can override env-file settings.

```bash
(
    export ENV_FILE=.env.clean-test
    source scripts/config.sh
    load_config && print_config
)
```

Check the intended project and endpoints before mutation. This validates effective Compose configuration, not whether containers are actually running.

```bash
docker compose --env-file .env.clean-test -f compose/compose.yaml up -d
docker compose --env-file .env.clean-test -f compose/compose.yaml ps
ENV_FILE=.env.clean-test ./scripts/setup.sh
```

`setup.sh` establishes or validates the NAAN, managers, shoulders and delegations. It rejects conflicting destinations and organisational associations. It is not transactional; earlier changes may have occurred before a later failure. `down` retains named volumes; `down -v` destroys them. Never use destructive reset on a ledger containing persistent identifiers that must be retained.

## Principal registration

Inspect manager and shoulder IDs independently on each installation using `arkhe manager list` and `arkhe shoulder list --naan 99999` within the appropriate minter container. The tested IDs are manager 1 and /s8 shoulder 2 on both installations. Do not assume those IDs in a new ledger.

For absent principals only (substitute verified local IDs):

```bash
docker compose --env-file .env.clean-test -f compose/compose.yaml exec -T sol-minter \
    arkhe client add delegation-test-s8 99999 --manager 1 --shoulder 2 \
    --authority manager --scopes 'ark:mint'
docker compose --env-file .env.clean-test -f compose/compose.yaml exec -T terra-minter \
    arkhe client add federation-test-s8 99999 --manager 1 --shoulder 2 \
    --authority manager --scopes 'ark:mint'
```

If already registered, inspect and reuse the principal rather than recreate it. The pinned CLI has no `client list`. Read-only PostgreSQL inspection was used to validate existing registrations. Generate a key only when needed using `arkhe client key CLIENT_NAME` on the correct minter. Key creation does not revoke older keys.

## Execute tests

```bash
(
    export ENV_FILE=.env.clean-test
    unset SOL_S8_API_KEY TERRA_S8_API_KEY
    ./scripts/delegated-mint-test.sh
)
```

Supply the clean deployment's keys at the hidden prompts. The subshell prevents overwriting primary deployment credentials. Each successful T3 execution mints a new ARK with a fresh request ID. Avoid concurrent issuance during snapshot comparisons.

Original regression:

```bash
(
    export ENV_FILE=.env.clean-test
    unset TERRA_API_KEY
    ./scripts/mint-test.sh
)
```

Supply Terra's /s7 key. The baseline script also accepts an optional request ID for idempotency testing. To verify an existing /s8 ARK independently:

```bash
(
    export ENV_FILE=.env.clean-test
    source scripts/config.sh
    load_config && EXPECTED_NAAN=99999 EXPECTED_SHOULDER=/s8 \
      EXPECTED_TARGET=https://example.org/federation-test \
      ./scripts/verify.sh 'REPLACE_WITH_EXISTING_ARK'
)
```

## Diagnostics and credential lifecycle

| Observation | Interpretation/action |
|---|---|
| 401 / ARKHE-1202 | Invalid credential; check deployment and principal |
| 403 / ARKHE-1303 | Principal has no active organisation; check principal association, not just requested shoulder |
| 307 / ARKHE-1306 | Delegation; Location is minter base URL, not /api/mint |
| `nothing matched` | Observed on empty Sol ARK listing with successful command status |
| Discovery returns plain text | Request `Accept: application/json` at `/.well-known/ark` |
| Duplicate client registration | Inspect existing registration, do not blindly recreate |

For credential inventory, connect to the appropriate database with `psql -U arkhe -d arkhe` through Compose exec. Inspect `\d client` and `\d credential` first. Tested read-only query:

```sql
SELECT c.id, cl.client_id, c.kind, c.prefix, c.active
FROM credential c JOIN client cl ON c.client_pk = cl.id
WHERE cl.client_id = 'delegation-test-s8'
ORDER BY c.id;
```

Use `federation-test-s8` for Terra. Match prefixes and principal to the retained key; do not rely solely on numeric ordering. Revoke obsolete credentials with `arkhe client revoke CREDENTIAL_ID` in the correct minter, verify active flags, then rerun the test. Never disclose plaintext keys or credential hashes. API-key authentication remains the experimental approach; institutional IAM is deferred until production architecture development.
