# Delegated minting — milestone closure and next investigations

11 December 2026

## Closure decision

The delegated minting milestone is experimentally complete. Continue evaluating Arkhe as the reference implementation for the persistent identifier authority layer; this is not production acceptance.

This record supplements `experimental-findings.md` dated 10 December. Update its regression completion date to 11 December and add C11 and the final /s7 regression to its evidence references. Retain any earlier R-series definitions in the existing repository; do not renumber them based on this supplement.

| Finding | Evidence | Implication |
|---|---|---|
| Explicit client-mediated delegation | T3.01–02, 05–06 | Client must validate trusted base URL, construct endpoint and authenticate separately. |
| Separate issuance ledgers | T3.03–04, 07 | Tested shoulder delegation does not require shared cross-installation ledger. |
| Independent API-key authentication | T3.05, 09 | Tested keys are not implicitly trusted at the destination; full scope isolation remains open. |
| Defensive administration | S7–9 | Conflicts and failed inspection stop setup; no transactional guarantee. |
| Reproducibility | C9–11, final /s7 regression | Topology, restart continuity and complete automation verified separately. |
| Credential lifecycle | Rotation/revocation exercise | Explicit inventory and revocation procedures required. |

## Evidence limitations

- Synthetic common NAAN, two shoulders, two installations on a single host; no external authority or cross-institution network tested.
- CLI inventories are not full database integrity checks; complete listings, stable raw snapshot ordering and no concurrent issuance are assumed.
- Public resolution checks redirects, not availability of target resource.
- T3.09 checks unauthenticated Sol only. Cross-shoulder authorisation, whole-NAAN authority and independent failure domains remain unverified.
- Changing delegation destinations was demonstrated, not safe migration of existing identifiers.
- Restart persistence is not backup recovery; stale-restore non-reassignment is a production-critical unresolved risk.
- API keys remain in use for experiments. OIDC/Keycloak belongs to production architecture development and is not a tested mitigation here.

## Next milestones

1. Shoulder-level authority and permission isolation (cross-shoulder mint/update boundaries and explicit scopes).
2. Failure isolation (minters, resolvers, databases and delegated destinations).
3. Whole-NAAN federation (authority semantics and discovery).
4. Delegation lifecycle (holds, retirement, migration; chained federation only if justified).
5. Production architecture (IAM, trust policies, backup and stale-restore protection, monitoring, security review and ownership).

## Repository closure

Review this supplement against the actual repository and reconcile the older test catalogue's exact V/S/C identifiers where available. Review `git status --short`, `git diff --check` and staged changes for secrets. Commit documentation separately from implementation. Suggested message: `docs: consolidate delegated minting milestone and test evidence`.

Once the intended branch is clean and the final commit verified, create an annotated tag:

```bash
git tag -a experiment-delegated-minting-v1.0 -m 'Validated delegated minting milestone'
git push origin experiment/federation-advanced
git push origin experiment-delegated-minting-v1.0
```

Tagging is a proposed operator action, not an action already performed. No merge to main is implied.
