#!/usr/bin/env bash
# Test: add yeevubot to a repo via the bots team
set -euo pipefail

GITHUB_TOKEN="${GITHUB_TOKEN_ORG:?GITHUB_TOKEN_ORG is required}"
GITHUB_USER="${GITHUB_USER_ORG:?GITHUB_USER_ORG is required}"
REPO_NAME="${REPO_NAME:?REPO_NAME is required}"

BOT_USER="${BOT_USER:-yeevubot}"

echo "==> Adding $BOT_USER as collaborator on $GITHUB_USER/$REPO_NAME..."

RESPONSE=$(curl -s -w "\nHTTP_STATUS:%{http_code}" \
  -X PUT "https://api.github.com/repos/$GITHUB_USER/$REPO_NAME/collaborators/$BOT_USER" \
  -H "Authorization: Bearer $GITHUB_TOKEN" \
  -H "Accept: application/vnd.github+json" \
  -d '{"permission": "pull"}')

BODY=$(echo "$RESPONSE" | sed -e 's/HTTP_STATUS:.*//')
STATUS=$(echo "$RESPONSE" | grep "HTTP_STATUS" | cut -d: -f2)

echo "HTTP Status: $STATUS"
echo "Body: ${BODY:-empty (success if 204)}"
