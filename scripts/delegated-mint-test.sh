#!/usr/bin/env bash
set -euo pipefail

# Arkhe Federation PoC — Delegated minting test.
#
# Tests client-mediated minting delegation
# from Sol to Terra under shoulder /s8.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

source "$SCRIPT_DIR/config.sh"

NAAN="99999"
SHOULDER="/s8"
EXPECTED_TARGET="${EXPECTED_TARGET:-https://example.org/federation-test}"

pass() {
    echo "[PASS] $*"
}

fail() {
    echo "[FAIL] $*" >&2
    exit 1
}

show_response_error() {
    jq '{code, message}' "$RESPONSE_FILE" >&2 ||
        echo "[INFO] Response was not valid JSON" >&2
}

for cmd in curl jq openssl mktemp awk sort grep; do
    command -v "$cmd" >/dev/null 2>&1 ||
        fail "Required command not found: $cmd"
done

echo "========================================"
echo "ARKHE DELEGATED MINTING TEST"
echo "========================================"

load_config || fail "Deployment configuration failed"

print_config
echo

# Obtain the Sol /s8 credential.
if [[ -z "${SOL_S8_API_KEY:-}" ]]; then
    [[ -t 0 ]] ||
        fail "Set SOL_S8_API_KEY when running non-interactively"

    read -rsp "Sol s8 API key: " SOL_S8_API_KEY
    echo
fi

[[ -n "$SOL_S8_API_KEY" ]] ||
    fail "No Sol API key supplied"

echo "[INFO] Sol API key received"

# Obtain the Terra /s8 credential.
if [[ -z "${TERRA_S8_API_KEY:-}" ]]; then
    [[ -t 0 ]] ||
        fail "Set TERRA_S8_API_KEY when running non-interactively"

    read -rsp "Terra s8 API key: " TERRA_S8_API_KEY
    echo
fi

[[ -n "$TERRA_S8_API_KEY" ]] ||
    fail "No Terra API key supplied"

echo "[INFO] Terra API key received"

REQUEST_ID="delegation-s8-$(openssl rand -hex 16)"

PAYLOAD=$(jq -n \
    --arg shoulder "$SHOULDER" \
    --arg request_id "$REQUEST_ID" \
    --arg target "$EXPECTED_TARGET" \
    '{
        shoulder: $shoulder,
        title: "Delegated Minting Authority Test",
        who: "Arkhe Federation PoC",
        when: "2026",
        url: $target,
        request_id: $request_id
    }')

echo "Namespace:  ${NAAN}${SHOULDER}"
echo "Request ID: $REQUEST_ID"
echo

# Capture the administrative ARK listing.
ledger_snapshot() {
    local service="$1"

    compose exec -T "$service" arkhe ark list
}

# Extract and sort ARK identifiers from a ledger snapshot.
ledger_identifiers() {
    awk '$1 ~ /^ark:/ { print $1 }' |
        LC_ALL=C sort
}

# Submit a mint request without following redirects.
# Return the HTTP status and capture response files.
mint_request() {
    local minter="$1"
    local api_key="$2"
    local -a auth_headers=()

    if [[ -n "$api_key" ]]; then
        auth_headers=(
            --header "Authorization: Bearer $api_key"
        )
    fi

    curl -q --silent --show-error \
        --max-time 30 \
        --output "$RESPONSE_FILE" \
        --dump-header "$HEADER_FILE" \
        --write-out '%{http_code}' \
        --request POST "$minter/api/mint" \
        "${auth_headers[@]}" \
        --header "Content-Type: application/json" \
        --data "$PAYLOAD"
}

echo "[INFO] Capturing initial ledger state"

SOL_BEFORE="$(ledger_snapshot sol-minter)" ||
    fail "Could not inspect Sol ledger"

TERRA_BEFORE="$(ledger_snapshot terra-minter)" ||
    fail "Could not inspect Terra ledger"

pass "Initial ledger state captured"


WORK_DIR="$(mktemp -d)"
trap 'rm -rf -- "$WORK_DIR"' EXIT

RESPONSE_FILE="$WORK_DIR/response.json"
HEADER_FILE="$WORK_DIR/headers.txt"

echo
echo "[INFO] Submitting mint request to Sol"

HTTP_STATUS=$(mint_request "$SOL_MINTER" "$SOL_S8_API_KEY") ||
    fail "Sol mint request failed"

if [[ "$HTTP_STATUS" != "307" ]]; then
    show_response_error
    fail "T3.01: Expected HTTP 307, got $HTTP_STATUS"
fi

pass "T3.01: Sol returned HTTP 307"

LOCATION=$(awk '
    tolower($1) == "location:" {
        sub(/^[^:]*:[[:space:]]*/, "")
        sub(/\r$/, "")
        print
    }
' "$HEADER_FILE")

[[ "$LOCATION" == "$TERRA_MINTER" ]] ||
    fail "T3.02: Unexpected redirect destination: $LOCATION"

pass "T3.02: Location identifies Terra minter"

jq -e \
    --arg shoulder "$SHOULDER" \
    --arg minter "$TERRA_MINTER" \
    '
        .code == "ARKHE-1306" and
        .detail.shoulder == $shoulder and
        .detail.minter == $minter
    ' "$RESPONSE_FILE" >/dev/null ||
    fail "Unexpected Arkhe delegation response"

pass "ARKHE-1306 delegation response verified"

SOL_AFTER="$(ledger_snapshot sol-minter)" ||
    fail "Could not re-inspect Sol ledger"

TERRA_AFTER="$(ledger_snapshot terra-minter)" ||
    fail "Could not re-inspect Terra ledger"

[[ "$SOL_BEFORE" == "$SOL_AFTER" ]] ||
    fail "T3.03: Sol ledger changed following delegation"

pass "T3.03: Sol ledger remains unchanged"

[[ "$TERRA_BEFORE" == "$TERRA_AFTER" ]] ||
    fail "T3.04: Terra ledger changed following delegation"

pass "T3.04: Terra ledger remains unchanged"

echo
echo "[INFO] Testing credential isolation"

HTTP_STATUS=$(mint_request "$TERRA_MINTER" "$SOL_S8_API_KEY") ||
    fail "Terra authentication test request failed"

if [[ "$HTTP_STATUS" != "401" ]]; then
    show_response_error
    fail "T3.05: Expected HTTP 401, got $HTTP_STATUS"
fi

jq -e '.code == "ARKHE-1202"' \
    "$RESPONSE_FILE" >/dev/null ||
    fail "T3.05: Unexpected Arkhe authentication error"

pass "T3.05: Terra rejected Sol credentials"

# Verify that rejected authentication has not
# resulted in any identifier issuance.
SOL_AFTER="$(ledger_snapshot sol-minter)" ||
    fail "Could not inspect Sol ledger"

TERRA_AFTER="$(ledger_snapshot terra-minter)" ||
    fail "Could not inspect Terra ledger"

[[ "$SOL_BEFORE" == "$SOL_AFTER" ]] ||
    fail "Sol ledger changed following rejected authentication"

[[ "$TERRA_BEFORE" == "$TERRA_AFTER" ]] ||
    fail "Terra ledger changed following rejected authentication"

pass "Both ledgers unchanged following rejected authentication"

echo
echo "[INFO] Submitting mint request to delegated authority"

HTTP_STATUS=$(mint_request "$LOCATION" "$TERRA_S8_API_KEY") ||
    fail "Terra mint request failed"

if [[ "$HTTP_STATUS" != "201" ]]; then
    show_response_error
    fail "T3.06: Expected HTTP 201, got $HTTP_STATUS"
fi

pass "T3.06: Terra accepted minting request"

ARK=$(jq -er '.ark | strings | select(length > 0)' \
    "$RESPONSE_FILE") ||
    fail "Terra response did not contain a valid ARK string"

EXPECTED_PREFIX="ark:${NAAN}${SHOULDER}"

[[ "$ARK" =~ ^"$EXPECTED_PREFIX"[a-zA-Z0-9]+$ ]] ||
    fail "Unexpected ARK identifier: $ARK"

pass "Minted ARK matches expected namespace"

echo "[INFO] Issued ARK: $ARK"

echo
echo "[INFO] Verifying exclusive issuance ownership"

SOL_AFTER="$(ledger_snapshot sol-minter)" ||
    fail "Could not inspect Sol ledger"

TERRA_AFTER="$(ledger_snapshot terra-minter)" ||
    fail "Could not inspect Terra ledger"

[[ "$SOL_BEFORE" == "$SOL_AFTER" ]] ||
    fail "T3.07: Sol ledger changed following Terra issuance"

pass "Sol ledger remains unchanged"

TERRA_IDS_BEFORE=$(ledger_identifiers <<< "$TERRA_BEFORE") ||
    fail "Could not extract initial Terra identifiers"

TERRA_IDS_AFTER=$(ledger_identifiers <<< "$TERRA_AFTER") ||
    fail "Could not extract final Terra identifiers"

if grep -Fxq -- "$ARK" <<< "$TERRA_IDS_BEFORE"; then
    fail "T3.07: Issued ARK already existed in Terra"
fi

TERRA_IDS_EXPECTED=$(
    printf '%s\n' "$TERRA_IDS_BEFORE" "$ARK" |
        awk 'NF' |
        LC_ALL=C sort
) || fail "Could not construct expected Terra ledger"

[[ "$TERRA_IDS_EXPECTED" == "$TERRA_IDS_AFTER" ]] ||
    fail "T3.07: Terra ledger differs from expected state"

pass "Terra ledger contains exactly one additional identifier"
pass "T3.07: Exclusive issuance ownership verified"

echo
echo "[INFO] Verifying federated resolution"

EXPECTED_NAAN="$NAAN" \
EXPECTED_SHOULDER="$SHOULDER" \
EXPECTED_TARGET="$EXPECTED_TARGET" \
    "$SCRIPT_DIR/verify.sh" "$ARK" ||
    fail "T3.08: Federated resolution failed"

pass "T3.08: Federated resolution verified"

echo
echo "[INFO] Testing unauthenticated minting rejection"

HTTP_STATUS=$(mint_request "$SOL_MINTER" "") ||
    fail "Unauthenticated mint request failed"

if [[ "$HTTP_STATUS" != "401" ]]; then
    show_response_error
    fail "T3.09: Expected HTTP 401, got $HTTP_STATUS"
fi

pass "Sol rejected unauthenticated minting request"

SOL_FINAL="$(ledger_snapshot sol-minter)" ||
    fail "Could not inspect final Sol ledger"

TERRA_FINAL="$(ledger_snapshot terra-minter)" ||
    fail "Could not inspect final Terra ledger"

[[ "$SOL_AFTER" == "$SOL_FINAL" ]] ||
    fail "Sol ledger changed following unauthenticated request"

[[ "$TERRA_AFTER" == "$TERRA_FINAL" ]] ||
    fail "Terra ledger changed following unauthenticated request"

pass "Both ledgers unchanged following unauthenticated request"
pass "T3.09: Unauthenticated minting rejection verified"

echo
echo "========================================"
echo "RESULT: DELEGATED MINTING VERIFIED"
echo "========================================"
echo "Deployment: $DEPLOYMENT_NAME"
echo "Namespace:  ${NAAN}${SHOULDER}"
echo "Request ID: $REQUEST_ID"
echo "Issued ARK: $ARK"
echo "Tests:      T3.01-T3.09 PASSED"
echo "========================================"