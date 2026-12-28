#!/usr/bin/env bash
# One command per step. Run in the Git Bash terminal, inside this folder.
#
#   bash go.sh start      get the new challenge from GitHub and put it in your org
#   bash go.sh dev 2      you wrote code on your laptop: save, deploy, check challenge 2
#   bash go.sh admin 2    you clicked in the org: bring it here, save, check challenge 2

ORG="sfm-dev"
cd "$(dirname "$0")" || exit 1
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

SF="sf"
command -v sf >/dev/null 2>&1 || SF="sf.cmd"

step() { echo; echo "== $1"; }
stop() { echo; echo "STOPPED: $1"; exit 1; }

deploy() {
  step "Deploying to your org"
  # --async: the older CLI crashes while it watches a deploy, so we ask for the status ourselves.
  "$SF" project deploy start --source-dir force-app --target-org "$ORG" --async --json >"$LOG" 2>&1
  local job status
  job="$(grep -o '0Af[A-Za-z0-9]\{15\}' "$LOG" | head -1)"
  [ -n "$job" ] || { cat "$LOG"; stop "The deploy did not start. Paste the lines above to Claude."; }
  for _ in $(seq 1 60); do
    "$SF" project deploy report --job-id "$job" --target-org "$ORG" --json >"$LOG" 2>&1
    status="$(grep -o '"status": *"[A-Za-z]*"' "$LOG" | head -1 | sed 's/.*"\([A-Za-z]*\)"$/\1/')"
    case "$status" in
      Succeeded) echo "Deployed."; return ;;
      Failed|SucceededPartial|Canceled)
        "$SF" project deploy report --job-id "$job" --target-org "$ORG" 2>&1 | grep -v 'update available'
        stop "Deploy status: $status. The errors are above." ;;
    esac
    sleep "${GO_WAIT:-4}"
  done
  stop "The deploy is still running (job $job). Wait a minute and run the same command again."
}

save() {
  step "Saving to Git"
  git add -A force-app checks || stop "Git could not save your files."
  if git diff --cached --quiet; then echo "Nothing new to save."
  else git commit -q -m "$1" || stop "Git could not save your files."
  fi
  git pull -q --rebase --autostash || stop "Git could not combine your work with GitHub. Change nothing and paste this to Claude."
  git push -q || stop "Your work is saved on the laptop, but the push failed. Paste this to Claude."
  echo "On GitHub: $(git log --oneline -1)"
}

check() {
  local file="checks/challenge-$1.apex"
  step "Checking challenge $1"
  if [ -f "$file" ]; then
    "$SF" apex run --file "$file" --target-org "$ORG" >"$LOG" 2>&1
    if grep -q 'USER_DEBUG.*checks passed' "$LOG"; then
      grep 'USER_DEBUG' "$LOG" | grep -E 'FAIL|checks passed' | sed 's/.*|ERROR|//'
    else
      grep -v -E 'Execute Anonymous:|update available|CODE_UNIT' "$LOG" | tail -20
      stop "The checker did not finish. Paste the lines above to Claude."
    fi
  else echo "There is no checker for challenge $1."
  fi

  local names=() f
  for f in force-app/main/default/classes/*Test.cls; do
    [ -e "$f" ] && names+=(--class-names "$(basename "$f" .cls)")
  done
  if [ ${#names[@]} -gt 0 ]; then
    "$SF" apex run test "${names[@]}" --target-org "$ORG" --result-format human --wait 10 >"$LOG" 2>&1
    grep -E '  Fail  ' "$LOG"
    if grep -q '^Outcome' "$LOG"; then echo "Old tests: $(grep '^Outcome' "$LOG" | awk '{print $2}')"
    else tail -15 "$LOG"; stop "The tests did not finish. Paste the lines above to Claude."
    fi
  fi
  echo; echo "Paste the lines under 'Checking challenge $1' to Claude."
}

need_number() { [[ "$1" =~ ^[0-9]+$ ]] || stop "Add the challenge number, for example: bash go.sh $CMD 2"; }

CMD="$1"
case "$CMD" in
  start)
    [ -z "$(git status --porcelain -- force-app checks)" ] || stop "You have work that is not saved yet. Run 'bash go.sh dev <number>' first."
    step "Getting the latest from GitHub"
    git pull -q --rebase || stop "Git could not get the latest files. Paste this to Claude."
    git log --oneline -1
    deploy
    echo; echo "Ready. Start practising." ;;
  dev)
    need_number "$2"
    save "Challenge $2: my code"      # saved first, so GitHub always has exactly what was deployed
    deploy
    check "$2" ;;
  admin)
    need_number "$2"
    LIST="checks/challenge-$2.txt"    # the parts of the org this challenge uses, one per line
    [ -f "$LIST" ] || stop "There is no file $LIST. Ask Claude to add it."
    step "Bringing your org changes to the laptop"
    PARTS=()
    while IFS= read -r line || [ -n "$line" ]; do
      line="${line%$'\r'}"
      [ -n "$line" ] && PARTS+=(--metadata "$line")
    done <"$LIST"
    "$SF" project retrieve start "${PARTS[@]}" --target-org "$ORG" >"$LOG" 2>&1
    # The older CLI can return an error code after a good retrieve, so we read the status it prints.
    grep -q 'Status: Succeeded' "$LOG" || { cat "$LOG"; stop "Could not bring the changes from the org."; }
    grep -E '│ (Created|Changed|Unchanged) ' "$LOG" | awk -F'│' '{print "  " $3 $4}'
    echo "Done."
    save "Challenge $2: my org changes"
    check "$2" ;;
  *) sed -n '4,6p' "$0" | sed 's/^#  *//' ;;
esac
