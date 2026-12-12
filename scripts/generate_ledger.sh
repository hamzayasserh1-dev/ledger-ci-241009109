#!/usr/bin/env bash

set -e

INPUT_DIR="${1:-batches}"
MAINTAINER_ID="241009109"
HIGH_VALUE_LIMIT=950

if [[ ! -d "$INPUT_DIR" ]]; then
    echo "Error: Input directory does not exist."
    exit 1
fi

shopt -s nullglob
files=("$INPUT_DIR"/*.csv)

if [[ ${#files[@]} -eq 0 ]]; then
    echo "Error: No CSV files found."
    exit 1
fi

total=0
approved_volume=0
issues=0
high_value=0

declare -A category_count
declare -A category_approved
declare -A category_issues

for file in "${files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        [[ -z "$tx_id" ]] && continue

        ((total += 1))

        if [[ "$status" == "APPROVED" ]]; then
            ((approved_volume += amount))
            ((category_approved["$category"] += amount))
        else
            ((issues += 1))
            ((category_issues["$category"] += 1))
        fi

        ((category_count["$category"] += 1))

        if (( amount > HIGH_VALUE_LIMIT )); then
            ((high_value += 1))
        fi

    done < "$file"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $MAINTAINER_ID"
echo "-Total Transactions: $total"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $issues"
echo "-High-Value Transactions (>$HIGH_VALUE_LIMIT): $high_value"
echo
echo "## Breakdown by Category"

for category in $(printf '%s\n' "${!category_count[@]}" | sort); do
    count=${category_count[$category]}
    approved=${category_approved[$category]:-0}
    category_issue=${category_issues[$category]:-0}

    if (( category_issue > 0 )); then
        result="REVIEW"
    else
        result="CLEAR"
    fi

    echo "-$category: $count transactions (\$$approved approved, $category_issue issues) [$result]"
done
