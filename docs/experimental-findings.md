# Experimental findings — delegated minting

**10 December 2026 | Advanced federation milestone | Audience: project leadership and technical maintainers**

## Executive summary

The experiment supports the feasibility of shoulder-level federation using Arkhe for e-MERLIN's persistent identifier infrastructure. Two independent ledgers operating under a synthetic common NAAN can delegate both resolution and minting without sharing their database. The delegated minting workflow requires explicit client participation and distinct authentication at the destination. The planned regression programme completed successfully on 10 December.

**Decision supported:** continue evaluating Arkhe as a candidate for the identifier authority layer. The evidence does not justify production acceptance or a conclusion that every authority boundary is enforced.

## Findings and significance

| Finding | Architectural implication | Evidence |
|---|---|---|
| Separate ledgers support shoulder delegation | Institutional services need not share a single issuance database for this topology | Original PoC; T3.03–04, T3.07; R3–4 |
| HTTP 307 advertises a minter base URL, not a complete mint endpoint | A federation-aware client must interpret the destination, build the API request and authenticate separately; blind redirect following is unsuitable | T3.01–02, T3.05–06 |
| Sol's key is rejected by Terra | Authentication boundaries are independent in the tested API-key configuration | T3.05 |
| Organisational association matters | A registered credential alone is insufficient for the tested delegation operation | `/s7` negative control; `/s8` success |
| Public resolution works independently of mint authentication | Resolution can remain a public service while minting is controlled | T3.08; original PoC |
| Delegation destinations can change while status remains delegated | Operational migration is plausible, but identifier continuity during migration is not yet established | S8 mint conflict and restoration |
| Setup rejects conflicting expectations and unavailable inspection | Repeatable deployment tooling can avoid silently replacing conflicting authority configuration | S7–9 |
| API key replacement does not revoke older credentials | Credential inventory, rotation and revocation need explicit operational procedures | Credential housekeeping; troubleshooting |
| Independent deployments reproduce outcomes | Behaviour is not dependent on the original experimental ledger state | C9, R1–4 |

## Implications for e-MERLIN

Maintain a narrow identity layer: Arkhe identifies datasets and other selected outputs and resolves identifiers to registered destinations. Scientific metadata belongs in the archive catalogue; FAIR Signposting is the intended post-resolution interoperability approach, not a tested part of this milestone. Replica discovery and compute-to-data decisions belong to a separate broker or service. Avoid introducing dependencies on astronomy-specific standards into the identifier layer unless required by an external interface.

An institutional minting service would need an explicit trust policy for delegated destinations, credentials associated with the target authority, retry/idempotency handling, and auditable issuance. The PoC uses known local endpoints, checks the Location against the configured destination, and intentionally does not forward credentials automatically. A general federated client has not been implemented.

## Limitations and unresolved decisions

- The local demonstration uses a synthetic NAAN, two shoulders, two installations, a shared host and trusted test clients. No external authority registration or cross-institutional network was exercised.
- Both installations advertise the same NAAN; general whole-NAAN authority semantics and conflicting authority claims remain open.
- Ledger assertions compare CLI-visible inventories, not every database record; they assume complete listings, stable output and no concurrent minting.
- The `/s7` negative control and `/s8` positive result changed both shoulder organisation association and principal configuration. They do not isolate the minimal sufficient authorisation conditions.
- Setup checks are defensive but not transactional. The administrative inspection failure test covers NAAN lookup specifically, not every failure path.
- Restart continuity is not backup recovery. Identifier non-reassignment after stale restore is a production-critical unresolved risk.
- API keys remain the experimental authentication method until production architecture development. OIDC/Keycloak is a candidate mitigation for credential lifecycle management, not a verified result of this milestone. External authentication must preserve Arkhe's local authority checks.

## Recommended next milestones

1. Shoulder-level permission isolation: test cross-shoulder and principal-scope boundaries independently of authentication.
2. Failure isolation: unavailable minters, resolvers, databases and delegated destinations.
3. Whole-NAAN federation: authority semantics, discovery and routing.
4. Delegation lifecycle: holds, retirement and migration; explore chained federation only where justified.
5. Production architecture: institutional IAM, trust policies, backups and non-reassignment guarantees, monitoring, security and operational ownership.

These are distinct investigations; none blocks closure of the current experimental milestone. See [test catalogue](test-catalogue.md) and [results](test-results.md) for evidence and acceptance boundaries.
