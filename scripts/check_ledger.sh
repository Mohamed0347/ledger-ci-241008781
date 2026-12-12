#!/usr/bin/env bash
exit 1
# check_ledger.sh
# Five-phase quality gate for the payment ledger project.
# Every failed check adds one to the global "failures" counter.

failures=0

# Phase 1: the project layout must be in place.
check_structure() {
    local path

    echo "--- Phase 1: structure ---"

    for path in batches scripts tests/sample_batches; do
        if [[ -d "$path" ]]; then
            echo "[PASS] directory exists: $path"
        else
            echo "[FAIL] directory missing: $path"
            failures=$((failures + 1))
        fi
    done

    if [[ -f tests/expected_output.txt ]]; then
        echo "[PASS] file exists: tests/expected_output.txt"
    else
        echo "[FAIL] file missing: tests/expected_output.txt"
        failures=$((failures + 1))
    fi
}

# Phase 2: every script has a shebang, is executable and has no syntax error.
check_scripts() {
    local script
    local first_line

    echo "--- Phase 2: script hygiene and syntax ---"

    local scripts=(scripts/*.sh)

    if [[ ! -e "${scripts[0]}" ]]; then
        echo "[FAIL] no shell script found in scripts/"
        failures=$((failures + 1))
        return
    fi

    for script in "${scripts[@]}"; do
        first_line=$(head -n 1 "$script")

        if [[ "$first_line" == "#!/usr/bin/env bash" || "$first_line" == "#!/bin/bash" ]]; then
            echo "[PASS] shebang ok: $script"
        else
            echo "[FAIL] wrong shebang in $script: $first_line"
            failures=$((failures + 1))
        fi

        if [[ -x "$script" ]]; then
            echo "[PASS] executable: $script"
        else
            echo "[FAIL] not executable: $script"
            failures=$((failures + 1))
        fi

        if bash -n "$script"; then
            echo "[PASS] syntax ok: $script"
        else
            echo "[FAIL] syntax error: $script"
            failures=$((failures + 1))
        fi
    done
}

# Phase 3: no card numbers, CVVs or secret keys inside the data or the scripts.
check_secrets() {
    local found

    echo "--- Phase 3: secret scan ---"

    # check_ledger.sh itself is skipped because it holds the patterns below.
    found=$(grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/)

    if [[ -n "$found" ]]; then
        echo "[FAIL] possible secret found:"
        echo "$found"
        failures=$((failures + 1))
    else
        echo "[PASS] no secret found"
    fi
}

# Phase 4: every CSV row has 4 columns, a known status and a numeric amount.
check_batches() {
    local file
    local row
    local line

    echo "--- Phase 4: CSV schema validation ---"

    local files=(batches/*.csv)

    if [[ ! -e "${files[0]}" ]]; then
        echo "[FAIL] no CSV file found in batches/"
        failures=$((failures + 1))
        return
    fi

    for file in "${files[@]}"; do
        if [[ -s "$file" ]]; then
            echo "[PASS] file is not empty: $file"
        else
            echo "[FAIL] file is empty: $file"
            failures=$((failures + 1))
        fi

        row=0
        while IFS=, read -r tx_id category status amount extra; do
            row=$((row + 1))
            line="[FAIL] $file row $row"

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "$line: expected exactly 4 columns"
                failures=$((failures + 1))
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "$line: bad status '$status'"
                failures=$((failures + 1))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "$line: bad amount '$amount'"
                failures=$((failures + 1))
            fi
        done < "$file"

        echo "[INFO] $file: $row row(s) checked"
    done
}

# Phase 5: the generated report must match the expected report exactly.
check_functional_test() {
    echo "--- Phase 5: automated functional test ---"

    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "[PASS] report matches tests/expected_output.txt"
    else
        echo "[FAIL] report differs from tests/expected_output.txt"
        failures=$((failures + 1))
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
