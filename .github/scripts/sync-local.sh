#!/bin/bash

set -euo pipefail

remote_branch=local
upstream_remote=https://github.com/omacom/omarchy.git

resolve_with_local_wins() {
  local path
  while IFS= read -r -d '' path; do
    if ! git checkout --ours -- "$path" 2>/dev/null; then
      git rm -f -- "$path"
    else
      git add -- "$path"
    fi
  done < <(git diff --name-only --diff-filter=U -z)
}

merge_ref() {
  local ref=$1 message=$2
  if git merge-base --is-ancestor "$ref" HEAD; then
    echo "Già aggiornato: $message"
    return
  fi
  if git merge-base --is-ancestor HEAD "$ref"; then
    git merge --ff-only "$ref"
    return
  fi
  if git merge --no-edit -X ours "$ref"; then
    return
  fi
  resolve_with_local_wins
  git commit --no-edit
}

git fetch --no-tags "$upstream_remote" refs/heads/quattro:refs/remotes/upstream/quattro
git push origin refs/remotes/upstream/quattro:refs/heads/quattro
git fetch origin "+refs/heads/$remote_branch:refs/remotes/origin/$remote_branch"
git switch --force-create "$remote_branch" "refs/remotes/origin/$remote_branch"
merge_ref refs/remotes/upstream/quattro "upstream/quattro"

page=1
while true; do
  pulls=$(curl --fail --silent --show-error \
    "https://api.github.com/repos/omacom/omarchy/pulls?state=open&per_page=100&page=$page" | \
    jq -r '.[] | select(.user.login == "aattilio") | .number')
  [[ -n $pulls ]] || break

  while IFS= read -r number; do
    [[ -n ${number:-} ]] || continue
    fetch_ref="refs/local-pr/$number"
    git fetch --no-tags "$upstream_remote" "refs/pull/$number/head:$fetch_ref"
    merge_ref "$fetch_ref" "omacom/omarchy PR #$number"
  done <<<"$pulls"

  ((page += 1))
done

git push origin "HEAD:refs/heads/$remote_branch"
