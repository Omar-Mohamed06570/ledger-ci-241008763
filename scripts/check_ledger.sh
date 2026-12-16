#!/usr/bin/env bash

failures=0

check_structure() {
    echo "Checking project structure..."

    local required_dirs=("batches" "scripts" "tests/sample_batches")

    for dir in "${required_dirs[@]}"; do
        if [[ ! -d "$dir" ]]; then
            echo "FAIL: Missing directory $dir"
            ((failures += 1))
        fi
    done

    if [[ ! -f "tests/expected_output.txt" ]]; then
        echo "FAIL: Missing expected_output.txt"
        ((failures += 1))
    fi
}

check_scripts() {
    echo "Checking shell scripts..."

    shopt -s nullglob
    local script_files=(scripts/*.sh)

    if [[ ${#script_files[@]} -eq 0 ]]; then
        echo "FAIL: No shell scripts found"
        ((failures += 1))
        return
    fi

    for script in "${script_files[@]}"; do
        if ! head -n 1 "$script" | grep -Eq '^#!/usr/bin/env bash$|^#!/bin/bash$'; then
            echo "FAIL: Invalid shebang in $script"
            ((failures += 1))
        fi

        if [[ ! -x "$script" ]]; then
            echo "FAIL: $script is not executable"
            ((failures += 1))
        fi

        if ! bash -n "$script"; then
            echo "FAIL: Syntax error in $script"
            ((failures += 1))
        fi
    done
}

check_secrets() {
    echo "Checking for sensitive data..."

    if grep -rnE --exclude="check_ledger.sh" \
        'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
        echo "FAIL: Possible sensitive data found"
        ((failures += 1))
    fi
}

check_batches() {
    echo "Checking CSV batches..."

    shopt -s nullglob
    local csv_files=(batches/*.csv)

    if [[ ${#csv_files[@]} -eq 0 ]]; then
        echo "FAIL: No batch CSV files found"
        ((failures += 1))
        return
    fi

    for file in "${csv_files[@]}"; do
        if [[ ! -s "$file" ]]; then
            echo "FAIL: Empty file $file"
            ((failures += 1))
            continue
        fi

        while IFS=, read -r tx_id category status amount extra; do
            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "FAIL: Invalid columns in $file"
                ((failures += 1))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "FAIL: Invalid status in $file: $status"
                ((failures += 1))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]] || (( amount <= 0 )); then
                echo "FAIL: Invalid amount in $file: $amount"
                ((failures += 1))
            fi

        done < "$file"
    done
}

check_functional_test() {
    echo "Running functional test..."

    if ! diff -u \
        <(./scripts/generate_ledger.sh tests/sample_batches) \
        tests/expected_output.txt; then
        echo "FAIL: Functional test did not match expected output"
        ((failures += 1))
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
