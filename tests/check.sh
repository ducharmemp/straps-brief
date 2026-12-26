set -eu
unset BRIEF_CF
run() { nvim --headless -u NONE -i NONE -l tests/run.lua 2>&1; }
output=$(run) || { echo "$output"; exit 1; }
[[ $output =~ passed:([1-9][0-9]*) ]]
count=${BASH_REMATCH[1]}
for ((i=1; i<=count; i++)); do
  if output=$(BRIEF_CF=$i run) || [[ $output != *"brief assertion $i failed"* ]]; then
    echo "Unexpected inversion $i: $output"
    exit 1
  fi
done
echo "Inversions: $count"
run
