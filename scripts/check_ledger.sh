#!/usr/bin/env bash

#!/usr/bin/env bash

FAILURES=0

pass() {
    echo "[PASS] $1"
}

fail() {
    echo "[FAIL] $1"
    ((FAILURES += 1))
}

echo "=================================="
echo " PAYMENT LEDGER QUALITY CHECKS"
echo "=================================="

# 1. Structure Check
echo
echo "1. Checking Project Structure..."

for path in batches scripts tests/sample_batches tests/expected_output.txt; do
    if [[ -e "$path" ]]; then
        pass "$path exists"
    else
        fail "$path is missing"
    fi
done

# 2. Script Hygiene and Syntax
echo
echo "2. Checking Scripts..."

for script in scripts/generate_ledger.sh scripts/check_ledger.sh; do
    if [[ -f "$script" ]]; then
        if [[ -x "$script" ]]; then
            pass "$script is executable"
        else
            fail "$script is not executable"
        fi

        if bash -n "$script"; then
            pass "$script syntax is valid"
        else
            fail "$script syntax is invalid"
        fi

        if head -n 1 "$script" | grep -Eq '^#!/(usr/bin/env bash|bin/bash)$'; then
            pass "$script has valid shebang"
        else
            fail "$script has invalid shebang"
        fi
    else
        fail "$script is missing"
    fi
done

# 3. Secret Scan
echo
echo "3. Scanning for Secrets..."

if grep -rnE --exclude=check_ledger.sh \
    'CARD_NUMBER=|CVV=|SECRET_KEY=' batches scripts; then
    fail "Potential secrets found"
else
    pass "No potential secrets found"
fi

# 4. CSV Schema Validation
echo
echo "4. Validating CSV Files..."

shopt -s nullglob
csv_files=(batches/*.csv tests/sample_batches/*.csv)

if [[ ${#csv_files[@]} -eq 0 ]]; then
    fail "No CSV files found"
else
    for file in "${csv_files[@]}"; do
        while IFS= read -r line || [[ -n "$line" ]]; do
            IFS=, read -r tx_id category status amount <<< "$line"

            if [[ -z "$tx_id" || -z "$category" || -z "$status" || -z "$amount" ]]; then
                fail "$file contains an empty field"
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                fail "$file contains an invalid status"
                continue
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                fail "$file contains an invalid amount"
                continue
            fi

            if [[ "$(awk -F',' '{print NF}' <<< "$line")" -ne 4 ]]; then
                fail "$file does not have exactly 4 columns"
                continue
            fi

            pass "$file row is valid"
        done < "$file"
    done
fi

# 5. Functional Test
echo
echo "5. Running Functional Test..."

if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
    pass "Generated report matches expected output"
else
    fail "Generated report does not match expected output"
fi

# Final Result
echo
echo "=================================="

if (( FAILURES == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $FAILURES CHECK(S) FAILED!"
    exit 1
fi

