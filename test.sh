#!/usr/bin/env bash
# Run from WSL. This suite tests a compiled Rattle binary, including its stdio planner.
set -euo pipefail
app=${1:-/opt/rattlegrapg-3237c1496/rattlegrapg-llm}
[[ -x "$app" ]] || { echo "Build the app first." >&2; exit 1; }
fail() { echo "FAIL $*" >&2; exit 1; }
facts=(email phone company interest budget hot)
weights=(10 15 10 25 20 20)
for ((mask=0; mask<64; mask++)); do
    args=()
    score=0
    for i in {0..5}; do
        if ((mask & (1 << i))); then
            args+=("${facts[i]}")
            score=$((score+weights[i]))
        fi
    done
    if (( (mask & 3) == 0 )); then want=ask_contact
    elif (( (mask & 8) == 0 )); then want=ask_interest
    elif (( score >= 70 )); then want=draft_demo
    elif (( (mask & 16) == 0 )); then want=ask_budget
    else want=draft_followup
    fi
    got=$("$app" "${args[@]}")
    grep -Fxq "RESULT score=$score/100" <<< "$got" || fail "score $mask"
    grep -Fxq "CALL 2 $want" <<< "$got" || fail "route $mask"
    [[ $(grep -c '^FINAL ' <<< "$got") == 1 ]] || fail "final $mask"
done
echo "PASS 64 lead combinations (score, route and one final answer)"
out=$("$app" email email hot hot)
grep -Fxq "RESULT score=30/100" <<< "$out" || fail duplicates
if "$app" invalid > /dev/null 2>&1; then fail invalid; fi
out=$(printf 'score\nreview\n' | "$app" --stdio phone interest)
grep -q '^FINAL Hold' <<< "$out" || fail review
out=$(printf 'draft_demo\nscore\nscore\nask_contact\n' | "$app" --stdio)
[[ $(grep -c '^REJECT ' <<< "$out") == 2 ]] || fail ordering
grep -q '^FINAL Ask' <<< "$out" || fail recovery
if out=$(printf 'a\nb\nc\nd\nscore\n' | "$app" --stdio); then fail limit; fi
grep -q '^STOP ' <<< "$out" || fail exhaustion
if "$app" --stdio < /dev/null > /dev/null; then fail eof; fi
out=$(printf 'score\ndraft_demo\nask_budget\n' | "$app" --stdio email interest)
grep -q '^REJECT ' <<< "$out" || fail policy
grep -q '^FINAL What budget' <<< "$out" || fail correction
echo "PASS 7 checks (duplicates, unknown input, review, ordering, limit, EOF, policy)"

for verdict in yes no invalid; do
    out=$(printf '%s\n' "$verdict" | "$app" --llm email phone interest hot)
    [[ "$out" == *"MODEL "* ]] || fail "missing model prompt"
    if [[ "$verdict" == no ]]; then want=draft_demo; else want=review; fi
    grep -Fxq "CALL 2 $want" <<< "$out" || fail "model $verdict"
done
if "$app" --llm </dev/null >/dev/null; then fail "missing answer"; fi
if "$app" --llm --stdio </dev/null >/dev/null; then fail "conflicting modes"; fi
echo "PASS 5 model protocol cases"
