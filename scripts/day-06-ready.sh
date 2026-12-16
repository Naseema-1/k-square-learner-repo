#!/usr/bin/env bash
# Day 6 setup check. Run it in Cloud Shell:  bash ~/fde/scripts/day-06-ready.sh
# It is safe to run again: it only installs what is missing.
set -euo pipefail

DAY="$(cd "$(dirname "$0")/.." && pwd)/days/day-06"
ENV="$HOME/day6env"

echo "1/3 Checking the Day 6 files..."
[ -f "$DAY/data/claims_activity_log.csv" ] || { echo "Day 6 files not found. Run: git -C ~/fde pull   (if that fails: mv ~/fde ~/fde-old && git clone https://github.com/ayushrajsd/k-square-learner-repo ~/fde)"; exit 1; }

echo "2/3 Installing DuckDB in a private Python folder ($ENV)..."
[ -d "$ENV" ] || python3 -m venv "$ENV"
"$ENV/bin/pip" install --quiet --upgrade duckdb
# Use this Python folder in every new terminal too.
grep -q "day6env/bin/activate" "$HOME/.bashrc" 2>/dev/null || echo "source $ENV/bin/activate" >> "$HOME/.bashrc"

echo "3/3 Asking the log one question..."
CLAIMS="$("$ENV/bin/python" - "$DAY/data/claims_activity_log.csv" <<'PY'
import sys, duckdb
print(duckdb.connect().execute(f"SELECT COUNT(DISTINCT claim_id) FROM read_csv('{sys.argv[1]}')").fetchone()[0])
PY
)"
if [ "$CLAIMS" = "200" ]; then
  echo "Day 6 ready: DuckDB works and the log has 200 claims."
  echo "Open a new terminal tab, or run: source ~/day6env/bin/activate"
else
  echo "Something is wrong: expected 200 claims, got $CLAIMS."; exit 1
fi
