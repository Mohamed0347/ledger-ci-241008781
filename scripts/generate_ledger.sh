#!/usr/bin/env bash
# generate_ledger.sh
# Reads the payment ledger CSV files and prints a Markdown audit report.
# Usage: ./scripts/generate_ledger.sh [target_dir]   (default: batches)

# Personal values for this student.
maintainer_id="241008781"
high_value_limit=550

# The directory to read is the first argument, "batches" by default.
target_dir="${1:-batches}"

# The directory must exist, otherwise there is nothing to read.
if [[ ! -d "$target_dir" ]]; then
    echo "ERROR: directory not found: $target_dir" >&2
    exit 1
fi

# Collect the CSV files of the directory in an indexed array.
csv_files=("$target_dir"/*.csv)

# The glob stays unchanged when nothing matches, so check the first entry.
if [[ ! -e "${csv_files[0]}" ]]; then
    echo "ERROR: no CSV files found in: $target_dir" >&2
    exit 1
fi

# Counters for the whole ledger.
total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

# Counters per category, keyed by the category name.
declare -A cat_tx
declare -A cat_approved
declare -A cat_issues

# Read every CSV file, one row at a time.
for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        # Skip rows without an ID or a category.
        if [[ -z "$tx_id" || -z "$category" ]]; then
            continue
        fi

        total_tx=$((total_tx + 1))
        cat_tx["$category"]=$(( ${cat_tx["$category"]:-0} + 1 ))

        # Approved money counts towards the volume of its category.
        if [[ "$status" == "APPROVED" ]]; then
            approved_volume=$((approved_volume + amount))
            cat_approved["$category"]=$(( ${cat_approved["$category"]:-0} + amount ))
        fi

        # Flagged and declined rows are the issues.
        if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            total_issues=$((total_issues + 1))
            cat_issues["$category"]=$(( ${cat_issues["$category"]:-0} + 1 ))
        fi

        # Count the rows above the high value limit.
        if (( amount > high_value_limit )); then
            high_value_tx=$((high_value_tx + 1))
        fi
    done < "$filepath"
done

# Print the summary lines of the report.
echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $maintainer_id"
echo "-Total Transactions: $total_tx"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $total_issues"
echo "-High-Value Transactions (>$high_value_limit): $high_value_tx"
echo ""
echo "## Breakdown by Category"

# Print one line per category, sorted so the diff test is always stable.
for category in "${!cat_tx[@]}"; do
    approved=${cat_approved["$category"]:-0}
    issues=${cat_issues["$category"]:-0}

    if (( issues > 0 )); then
        flag="[REVIEW]"
    else
        flag="[CLEAR]"
    fi

    echo "-$category: ${cat_tx["$category"]} transactions (\$$approved approved, $issues issues) $flag"
done | sort
CARD_NUMBER=4111-2222-3333-4444
