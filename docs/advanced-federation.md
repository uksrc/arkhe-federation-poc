# Advanced federation — delegated minting milestone

**Acceptance date:** 11 December 2026  
**Branch:** `experiment/federation-advanced`  
**Proposed tag:** `experiment-delegated-minting-v1.0`  
**Arkhe revision:** `3e61cc73872ed3f7913349b4ddab18687b0febbc`

This is an experimental acceptance record, not production approval. It supplements the original federation PoC documentation. All nine T3 assertions passed in the primary and independently provisioned deployments; the original /s7 regression also passed.

## Architecture

Sol delegates both minting and resolution for two shoulders under synthetic NAAN 99999. Terra owns issuance for these shoulders. Each installation has its own PostgreSQL ledger, shared by its own minter and resolver; there is no shared database between installations.

| Shoulder | Sol | Terra |
|---|---|---|
| /s7 | Delegated; no organisation | Active; Federation Organisation |
| /s8 | Delegated; Federation Organisation | Active; Federation Organisation |

The organisation was onboarded under /s8 on Sol and /s7 on Terra. Terra /s8 was subsequently allocated to its existing manager. Numeric manager and shoulder identifiers are local to each database.

```mermaid
sequenceDiagram
    participant C as Client
    participant S as Sol minter
    participant T as Terra minter
    C->>S: POST /api/mint, Sol credential
    S-->>C: 307, Location = Terra base URL
    C->>T: POST /api/mint, Terra credential, same payload
    T-->>C: 201, new ARK
```

The client validates the Location against a trusted configured endpoint before constructing the second request. Sol does not proxy issuance. Public resolution uses Sol HTTP 303 to Terra's ARK endpoint, followed by Terra HTTP 302 to the registered resource. The verifier checks each redirect independently, not availability of the final resource.

## Scope and boundaries

Arkhe provides identity, controlled issuance and resolution. Scientific metadata remains in the archive catalogue, with FAIR Signposting intended after resolution. Replica selection and compute scheduling are outside the identifier authority layer. No catalogue integration or Signposting validation is claimed here.

## Evidence and operation

- [Deployment and operation](advanced-operation.md)
- [Test catalogue and final results](advanced-test-catalogue.md)
- [Findings and remaining investigations](advanced-closure.md)

The original PoC baseline should be preserved. These supplementary documents need not replace existing architecture, manual walkthrough or troubleshooting files.
