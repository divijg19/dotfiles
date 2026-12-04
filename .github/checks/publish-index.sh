#!/usr/bin/env bash
set -euo pipefail
trap 'echo "Repository index refresh failed." >> "$GITHUB_STEP_SUMMARY"' ERR

workdir="$(mktemp -d)"
trap 'rm -rf -- "$workdir"' EXIT
cd "$workdir"
git init --initial-branch=repository-index
git remote add origin "https://github.com/$GITHUB_REPOSITORY.git"
gh auth setup-git --hostname github.com

if git ls-remote --exit-code origin refs/heads/repository-index; then
  git fetch origin refs/heads/repository-index
  git switch -C repository-index FETCH_HEAD
else
  status=$?
  if [[ $status != 2 ]]; then
    echo "Could not check the repository-index branch." >&2
    echo "Repository index refresh failed." >> "$GITHUB_STEP_SUMMARY"
    exit "$status"
  fi
fi

gh api --paginate --slurp \
  "/users/$GITHUB_REPOSITORY_OWNER/repos?type=owner&sort=full_name&per_page=100" |
  jq --arg owner "$GITHUB_REPOSITORY_OWNER" '
    [ .[][] | select(.private == false and
        (.owner.login | ascii_downcase) == ($owner | ascii_downcase))
      | {name, archived, fork} ]
    | unique_by(.name | ascii_downcase)
  ' > repositories.json
jq -ef "$GITHUB_WORKSPACE/.github/checks/repository-index.jq" repositories.json >/dev/null
count="$(jq 'length' repositories.json)"

git add repositories.json
if git diff --cached --quiet; then
  echo "Repository index unchanged ($count repositories)." >> "$GITHUB_STEP_SUMMARY"
  exit 0
fi
git -c user.name=github-actions[bot] \
    -c user.email=41898282+github-actions[bot]@users.noreply.github.com \
    -c commit.gpgsign=false commit -m 'Refresh public repository index'
git push origin HEAD:refs/heads/repository-index
echo "Repository index published ($count repositories)." >> "$GITHUB_STEP_SUMMARY"
