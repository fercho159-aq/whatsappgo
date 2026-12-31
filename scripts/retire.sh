#!/usr/bin/env bash
# Withdraws every installed copy that has the retirement check, or allows them
# again. Copies notice within about half an hour; nobody's data is deleted.
#   scripts/retire.sh on "Message people will read"
#   scripts/retire.sh off
# Needs gh and a public repository holding status.json (see desktop/src/retirement.cpp).
set -euo pipefail
repo="fercho159-aq/whatsappgo-status"
case "${1:-}" in
  on) retired=true ;;
  off) retired=false ;;
  *) echo "usage: $0 on [message] | off" >&2; exit 2 ;;
esac
content="$(jq -n --argjson retired "${retired}" --arg message "${2:-}" '{retired: $retired, message: $message}' | base64 | tr -d '\n')"
# Absent the first time, when the file is being created.
sha="$(gh api "repos/${repo}/contents/status.json?ref=main" --jq .sha 2>/dev/null)" || sha=""
gh api -X PUT "repos/${repo}/contents/status.json" -f branch=main -f message="retired: ${retired}" \
  -f content="${content}" ${sha:+-f sha="${sha}"} --jq .content.html_url
