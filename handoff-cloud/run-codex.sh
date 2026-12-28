#!/usr/bin/env bash
# Black Ledger: starts Codex on the work order and restarts it until the run is done.
# Run in Git Bash on the owner's PC:   bash run-codex.sh
# To stop it: make the file F:\UndeadLords\Black-Ledger\Shared\Claims\STOP.txt
set -u
ROOT="${ROOT:-/f/UndeadLords/Black-Ledger}"
REPO_URL="https://github.com/ViciousRumor/UDL-Path-of-Mortal-Ascension..git"
PARKED="addon-0.268.0-parked"
MAX_ROUNDS="${MAX_ROUNDS:-40}"
# Flags for a run with no questions. NOT tried by the session that wrote this file.
# Check them with `codex exec --help` and change this one line if your version differs.
CODEX_FLAGS="${CODEX_FLAGS:---full-auto -c sandbox_workspace_write.network_access=true}"

mkdir -p "$ROOT/Scratch/Codex" "$ROOT/Shared/Claims" "$ROOT/Shared/For-The-Sheet" || exit 1
cd "$ROOT" || exit 1
LOG="Shared/For-The-Sheet/Launcher-Log.txt"
say() { echo "$(date -u +%Y-%m-%dT%H:%MZ) $*" | tee -a "$LOG"; }

for tool in git gh codex; do
  command -v "$tool" >/dev/null || { say "STOP: $tool is not on PATH."; exit 1; }
done
gh auth status >/dev/null 2>&1 || { say "STOP: gh is not signed in. Run: gh auth login"; exit 1; }

if [ ! -d Repo2/.git ]; then
  git clone "$REPO_URL" Repo2 || { say "STOP: clone failed."; exit 1; }
fi
git -C Repo2 fetch origin "$PARKED" || { say "STOP: fetch failed."; exit 1; }
git -C Repo2 show "FETCH_HEAD:handoff-cloud/CODEX-PROMPT.md" > Scratch/Codex/CODEX-PROMPT.md \
  || { say "STOP: the work order is not on $PARKED."; exit 1; }

FIRST="Read the file Scratch/Codex/CODEX-PROMPT.md in this folder from the first line to the last. It is your work order from the owner. Do it in full, in order, without asking questions."
NEXT="You are a restart of the worker Codex-main. Read Scratch/Codex/CODEX-PROMPT.md from the first line to the last, then its section Restart, then Shared/For-The-Sheet/Run-Log.md and every file in Shared/Claims. Go on at the first step that is not done."

round=1
while [ "$round" -le "$MAX_ROUNDS" ]; do
  if grep -qs '^DONE' Shared/Claims/BUILDER.txt; then say "Finished: BUILDER is DONE."; exit 0; fi
  if [ -f Shared/Claims/STOP.txt ]; then say "Stopped by STOP.txt."; exit 0; fi
  if [ -f Shared/Claims/NEEDS-OWNER.txt ]; then say "Waiting for the owner. See NEEDS-OWNER.txt."; exit 0; fi
  if [ -f Shared/For-The-Sheet/Run-Log.md ]; then msg="$NEXT"; else msg="$FIRST"; fi
  say "Round $round starts."
  # shellcheck disable=SC2086
  codex exec $CODEX_FLAGS "$msg"
  say "Round $round ended with exit code $?."
  round=$((round + 1))
  sleep 60
done
say "Stopped after $MAX_ROUNDS rounds without DONE. Read Run-Log.md."
exit 1
