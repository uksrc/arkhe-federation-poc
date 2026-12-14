# Advanced federation — test catalogue and acceptance record

**Final acceptance:** 11 December 2026. Results are based on operator-reported executions in the project conversation, not independently collected raw logs. The catalogue preserves confirmed identifiers; earlier subtest numbering not available in the reviewed record is grouped rather than invented.

## Prior baseline

| Test | Purpose and observed outcome | Result |
|---|---|---|
| Test 1 | Resolver continues working while its minter is stopped, using a shared local ledger. | Pass |
| Test 2 | Direct Terra /s7 mint; Sol 303 and Terra 302; separate ledgers. | Pass |
| Baseline idempotency | Same request ID returns same ARK, first 201 and subsequent 200. | Pass |

## T3 — delegated minting

Manually exercised before automation; subsequently automated and passed on both experimental deployments. Each execution uses a fresh request ID and the same payload throughout its minting sequence.

| ID | Purpose / acceptance | Observed result |
|---|---|---|
| T3.01 | Authenticated Sol mint request returns 307. | Pass |
| T3.02 | Location equals configured Terra minter base URL; response ARKHE-1306 identifies correct shoulder and destination. | Pass |
| T3.03 | Sol inventory unchanged after delegation. | Pass |
| T3.04 | Terra inventory unchanged after delegation. | Pass |
| T3.05 | Terra rejects Sol key with 401 / ARKHE-1202; both inventories unchanged. | Pass |
| T3.06 | Terra accepts its own key, returns 201 and an ARK under 99999/s8. | Pass |
| T3.07 | Sol unchanged; Terra identifier inventory equals previous inventory plus exactly the returned ARK. | Pass |
| T3.08 | Sol 303 points to Terra ARK; Terra 302 points to expected target. | Pass |
| T3.09 | Unauthenticated Sol mint rejected with 401; post-issuance inventories unchanged. | Pass |

Additional negative control: Sol /s7 principal without active organisation returned 403 / ARKHE-1303. Positive /s8 configuration changed both principal and shoulder association, so minimal sufficient authorisation conditions remain unisolated.

## V — generalised resolution verifier

V1–V7 reported passed. Confirmed coverage includes valid /s7 and /s8 resolution, expected namespace and shoulder validation (including case-sensitive rejection), and independent exact HTTP status and destination checks. The precise mapping of these cases to individual V numbers is not available in the reviewed record; reconcile against the existing repository test catalogue before assigning individual IDs.

## S — setup and conflict tests

| ID | Purpose / observed outcome | Result |
|---|---|---|
| Earlier setup checks | Repeat setup validates existing records and delegation; no additional records required. Individual S1–S6 mapping not recovered. | Pass (grouped) |
| S7 | Temporary script changes expected organisation: detects both missing and unexpected association, exits 1, preserves existing records; original script passes. | Pass |
| S8.1–6 | Introduce wrong resolution destination; discover conflict, setup fails without overriding it; restore correct destination and setup passes. | Pass |
| S8.7–12 | Introduce wrong minting destination while delegated; discover conflict, setup fails without overriding it; restore and pass. | Pass |
| S9 | Stop Terra database while minter remains running; NAAN inspection fails, setup stops rather than creating a replacement; restart database and setup passes. | Pass |

S7 changes expected configuration rather than modifying actual association. S9 exercises NAAN inspection failure, not every lookup path.

## C — configuration and deployment tests

| ID | Purpose / observed outcome | Result |
|---|---|---|
| C1–C6 (grouped) | Earlier configuration and regression checks; exact individual mapping unavailable in reviewed record. Retain existing catalogue descriptions. | Reported pass |
| C7–C8 (grouped) | Shared config and mint regression: stale endpoint override, missing env-file rejection, repeat request ID and correct resolution. | Pass |
| C9 | Independently provision clean project and ledger volumes; create topology from absent NAAN; repeat setup without additions. | Pass |
| C10 | Restart WSL; derive endpoints again, retain existing ARKs and resolve them; new mint succeeds. | Pass |
| C11 | Execute completed T3 automation against independently provisioned clean deployment; final /s7 baseline regression. | Pass |

C11 confirmed existing principal registrations and reused retained deployment-specific keys, rather than requiring new registrations. The original experimental environment was not intentionally modified. C11 is not a second from-zero installation: that was C9. The planned extra repeat of T3, clean provisioning and restart tests was removed as redundant.

### C11 acceptance details

| ID | Assertion | Result |
|---|---|---|
| C11.01 | Clean services available | Pass |
| C11.02 | Existing topology verified | Pass |
| C11.03 | Sol /s8 principal established | Pass |
| C11.04 | Terra /s8 principal established | Pass |
| C11.05 | Independent credentials available | Pass |
| C11.06 | Correct endpoints derived | Pass |
| C11.07 | T3.01–09 pass | Pass |
| C11.08 | Primary deployment left untouched by intended commands | Pass (operator workflow; no independent state audit) |

## Supporting operational evidence

Credential replacement and explicit revocation were exercised for both /s8 principals. Retained credentials continued working. Administrative queries confirmed active flags; this is not a general credential security audit.

The final baseline /s7 mint and resolution regression passed on 11 December. No further tests are required to close this experimental milestone. Production acceptance remains out of scope.
