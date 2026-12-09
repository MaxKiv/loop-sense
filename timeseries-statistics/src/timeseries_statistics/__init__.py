import argparse
import sys

import pandas as pd


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Audit timing quality of a timeseries CSV."
    )
    parser.add_argument(
        "csv_path",
        type=str,
        help="Path to the CSV file to analyze (argument #1).",
    )
    args = parser.parse_args()

    try:
        df = pd.read_csv(args.csv_path)
    except FileNotFoundError:
        print(f"Error: file not found: {args.csv_path}", file=sys.stderr)
        return 1
    except Exception as exc:
        print(f"Error reading CSV: {exc}", file=sys.stderr)
        return 1

    # --- Timing quality checks ---
    # (Adapt these to your actual timestamp column name.)
    ts_col = "time"  # change if your CSV uses a different name
    if ts_col not in df.columns:
        print(f"Error: column '{ts_col}' not found in CSV.", file=sys.stderr)
        return 1

    df[ts_col] = pd.to_datetime(df[ts_col], errors="coerce")
    parsing_failures = df[ts_col].isna().sum()

    df = df.sort_values(ts_col)
    duplicates = df.duplicated(subset=[ts_col]).sum()
    is_ordered = df[ts_col].is_monotonic_increasing

    time_diffs = df[ts_col].diff().dropna()
    interval_statistics = time_diffs.describe()
    interval_counts = time_diffs.value_counts()
    dominant_interval = interval_counts.index[0] if len(interval_counts) else None
    irregular_count = len(interval_counts) - (1 if dominant_interval else 0)
    avg_sps = 1.0 / time_diffs.mean().total_seconds()
    experiment_duration = df[ts_col].max() - df[ts_col].min()

    print(f"File: {args.csv_path}")
    print(f"Experiment duration: {experiment_duration}")
    print(f"Rows: {len(df)}")
    print(f"Unparseable timestamps: {parsing_failures}")
    print(f"Duplicate timestamps: {duplicates}")
    print(f"Monotonic increasing: {is_ordered}")
    if dominant_interval is not None:
        print(f"Dominant interval: {dominant_interval}")
        print(f"avg samples per second: {avg_sps}")
        print(f"Distinct interval values: {len(interval_counts)}")
        if irregular_count > 0:
            print(f"Non-dominant intervals: {irregular_count}")

    print(f"time interval statistics:\n{interval_statistics}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
