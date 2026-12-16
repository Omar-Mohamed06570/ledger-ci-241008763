#!/usr/bin/env bash
CARD_NUMBER=4111-2222-3333-4444

target_dir="${1:-batches}"
maintainer_id="241008763"
high_value_limit=650

if [[ ! -d "$target_dir" ]]; then
    echo "ERROR: Directory not found: $target_dir" >&2
    exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)

if [[ ${#csv_files[@]} -eq 0 ]]; then
    echo "ERROR: No CSV files found in $target_dir" >&2
    exit 1
fi

total_transactions=0
approved_volume=0
issues=0
high_value_transactions=0

declare -A category_total
declare -A category_approved
declare -A category_issues

for file in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        [[ -z "$tx_id" ]] && continue

        ((total_transactions += 1))
        category_total["$category"]=$(( ${category_total["$category"]:-0} + 1 ))

        if [[ "$status" == "APPROVED" ]]; then
            ((approved_volume += amount))
            category_approved["$category"]=$(( ${category_approved["$category"]:-0} + amount ))
        elif [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            ((issues += 1))
            category_issues["$category"]=$(( ${category_issues["$category"]:-0} + 1 ))
        fi

        if (( amount > high_value_limit )); then
            ((high_value_transactions += 1))
        fi

    done < "$file"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $maintainer_id"
echo "-Total Transactions: $total_transactions"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $issues"
echo "-High-Value Transactions (>$high_value_limit): $high_value_transactions"
echo
echo "## Breakdown by Category"

while IFS= read -r category; do
    count=${category_total["$category"]}
    approved=${category_approved["$category"]:-0}
    category_issue=${category_issues["$category"]:-0}

    if (( category_issue > 0 )); then
        result="REVIEW"
    else
        result="CLEAR"
    fi

    echo "-$category: $count transactions (\$$approved approved, $category_issue issues) [$result]"
done < <(printf '%s\n' "${!category_total[@]}" | sort)
