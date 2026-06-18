#!/usr/bin/env bash
# Full programmatic deployment:
#   1. Create GitHub repo
#   2. Add yeevubot as collaborator (read access)
#   3. Push local code to it
#   4. Register on Coolify + trigger deploy
# Usage: source .env && ./deploy.sh

set -euo pipefail

# --- Required env vars ---
COOLIFY_URL="${COOLIFY_URL:?COOLIFY_URL is required}"
COOLIFY_TOKEN="${COOLIFY_TOKEN:?COOLIFY_TOKEN is required}"
SERVER_UUID="${COOLIFY_SERVER_UUID:?COOLIFY_SERVER_UUID is required}"
PROJECT_UUID="${COOLIFY_PROJECT_UUID:?COOLIFY_PROJECT_UUID is required}"
GITHUB_TOKEN="${GITHUB_TOKEN_ORG:?GITHUB_TOKEN_ORG is required}"
GITHUB_USER="${GITHUB_USER_ORG:?GITHUB_USER_ORG is required}"

# --- Optional ---
APP_NAME="${APP_NAME:-coolify-test}"
ENVIRONMENT="${ENVIRONMENT:-production}"
GIT_BRANCH="${GIT_BRANCH:-main}"
REPO_NAME="${REPO_NAME:-$APP_NAME}"
REPO_PRIVATE="${REPO_PRIVATE:-false}"
# Optional explicit domain. Use an https:// URL to have Coolify provision a
# Let's Encrypt certificate (SSL). Leave empty to let Coolify auto-assign an
# http:// sslip.io domain.
APP_DOMAIN="${APP_DOMAIN:-}"

REPO_URL="https://github.com/$GITHUB_USER/$REPO_NAME"

# -------------------------------------------------------
# STEP 1: Create GitHub repo
# -------------------------------------------------------
echo "==> [1/3] Creating GitHub repo: $REPO_URL"

CREATE_REPO_RESPONSE=$(curl -s -X POST "https://api.github.com/orgs/$GITHUB_USER/repos" \
  -H "Authorization: Bearer $GITHUB_TOKEN" \
  -H "Accept: application/vnd.github+json" \
  -d "{
    \"name\": \"$REPO_NAME\",
    \"private\": $REPO_PRIVATE,
    \"auto_init\": false,
    \"description\": \"Auto-deployed via Coolify\"
  }")

REPO_EXISTS=$(echo "$CREATE_REPO_RESPONSE" | python3 -c "
import sys, json
d = json.load(sys.stdin)
if 'errors' in d or d.get('message','') == 'Repository creation failed.':
    print('exists')
else:
    print(d.get('full_name', ''))
" 2>/dev/null || true)

if [[ "$REPO_EXISTS" == "exists" ]]; then
  echo "    Repo already exists, continuing..."
elif [[ -z "$REPO_EXISTS" ]]; then
  echo "ERROR: Failed to create GitHub repo. Response:"
  echo "$CREATE_REPO_RESPONSE"
  exit 1
else
  echo "    Created: $REPO_EXISTS"
fi

# -------------------------------------------------------
# STEP 2: Add yeevubot as collaborator with read access
# -------------------------------------------------------
BOT_USER="${BOT_USER:-yeevubot}"

echo ""
echo "==> [2/4] Adding $BOT_USER as collaborator on $REPO_NAME"

COLLAB_RESPONSE=$(curl -s -X PUT "https://api.github.com/orgs/$GITHUB_USER/teams/bots/repos/$GITHUB_USER/$REPO_NAME" \
  -H "Authorization: Bearer $GITHUB_TOKEN" \
  -H "Accept: application/vnd.github+json" \
  -d "{\"permission\": \"pull\"}")

if [[ -z "$COLLAB_RESPONSE" ]]; then
  echo "    $BOT_USER added via bots team"
else
  echo "    Response: $COLLAB_RESPONSE"
fi

# -------------------------------------------------------
# STEP 3: Push local code to GitHub
# -------------------------------------------------------
echo ""
echo "==> [3/4] Pushing code to $REPO_URL"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Init git if needed
if [[ ! -d "$SCRIPT_DIR/.git" ]]; then
  git -C "$SCRIPT_DIR" init
  git -C "$SCRIPT_DIR" checkout -b "$GIT_BRANCH"
fi

# Set remote (replace if already exists)
if git -C "$SCRIPT_DIR" remote get-url origin &>/dev/null; then
  git -C "$SCRIPT_DIR" remote set-url origin "git@github.com:$GITHUB_USER/$REPO_NAME.git"
else
  git -C "$SCRIPT_DIR" remote add origin "git@github.com:$GITHUB_USER/$REPO_NAME.git"
fi

git -C "$SCRIPT_DIR" add .
git -C "$SCRIPT_DIR" diff --cached --quiet || git -C "$SCRIPT_DIR" commit -m "deploy: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
git -C "$SCRIPT_DIR" push -u origin "$GIT_BRANCH"

echo "    Code pushed to $REPO_URL"

# -------------------------------------------------------
# STEP 4: Register on Coolify + trigger deploy
# -------------------------------------------------------
echo ""
echo "==> [4/4] Registering app on Coolify and triggering deploy"

# Include a domain only when APP_DOMAIN is set (https:// => SSL via Let's Encrypt)
DOMAINS_FIELD=""
if [[ -n "$APP_DOMAIN" ]]; then
  DOMAINS_FIELD="\"domains\": \"$APP_DOMAIN\","
  echo "    Using domain: $APP_DOMAIN"
fi

RESPONSE=$(curl -s -X POST "$COOLIFY_URL/api/v1/applications/public" \
  -H "Authorization: Bearer $COOLIFY_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{
    $DOMAINS_FIELD
    \"name\": \"$APP_NAME\",
    \"project_uuid\": \"$PROJECT_UUID\",
    \"server_uuid\": \"$SERVER_UUID\",
    \"environment_name\": \"$ENVIRONMENT\",
    \"git_repository\": \"$REPO_URL\",
    \"git_branch\": \"$GIT_BRANCH\",
    \"build_pack\": \"dockerfile\",
    \"ports_exposes\": \"3000\"
  }")

echo "    Coolify response:"
echo "$RESPONSE" | python3 -m json.tool 2>/dev/null || echo "$RESPONSE"

APP_UUID=$(echo "$RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin).get('uuid',''))" 2>/dev/null || true)

if [[ -z "$APP_UUID" ]]; then
  echo "ERROR: Could not parse application UUID. Check the response above."
  exit 1
fi

echo "    Application UUID: $APP_UUID"
echo "    Triggering deployment..."

DEPLOY_RESPONSE=$(curl -s -X GET "$COOLIFY_URL/api/v1/deploy?uuid=$APP_UUID&force=false" \
  -H "Authorization: Bearer $COOLIFY_TOKEN")

echo "    Deploy response:"
echo "$DEPLOY_RESPONSE" | python3 -m json.tool 2>/dev/null || echo "$DEPLOY_RESPONSE"

echo ""
echo "=================================================="
echo "Done!"
echo "  GitHub repo : $REPO_URL"
echo "  Coolify app : $COOLIFY_URL/project/$PROJECT_UUID"
echo "=================================================="
