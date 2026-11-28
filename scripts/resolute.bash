#!/usr/bin/env bash

#
# resolute - AI assisted Git merge/rebase conflict resolution using vim
# Copyright (C) 2026  notweerdmonk
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.
#

# resolute.bash
# notweerdmonk 2026

RESOULUTE_VIM_PATH="${RESOULUTE_VIM_PATH:-./scripts/resolute.vim}"

git-resolve-vim() {
  local select

  select='left'
  [[ $# -ne 0 ]] && select="$1" && shift

  resolve_fn_call="bufdo :call ResolveGitConflicts('$select') | :write"

  printf "Launching vim to resolve conflicts for %s\n" "$@"
  vim -Nu NONE -S scripts/resolve-merge-conflicts.vim -n -es "$@" \
    +"$resolve_fn_call" +"quit"

  return 0
}

check-conflicts() {
  [[ $# -eq 0 ]] && return 255

  local add=0
  [[ "$1" =~ ^(-a|--add)$ ]] && add=1 && shift 

  if ! grep -Eq '^(<{7,}|={7,}|>{7,}|\|{7,})([[:space:]].*)?$' -- "$@"
  then
    [[ $add -ne 0 ]] && git add $@
    return 0
  fi
  return 1
}

resolve-conflicts() {
  local select

  select='left'
  [[ $# -ne 0 ]] && select="$1" && shift

  gitstatus="$(git status --porcelain=v1 -uno)"
  printf "%s\n\n" "$gitstatus"

  mapfile -t conflicts < <(git diff --name-only --diff-filter=U)
  echo Resolving conflicts for
  printf "%s\n\n" "${conflicts[@]}"

  git-resolve-vim "$select" "${conflicts[@]}"
  echo

  if ! check-conflicts --add $conflicts
  then
    echo Conflicts not resolved
    return 1
  else
    printf "%s\n%s\n" "Conflicts resolved for" "$conflicts"
  fi
  return 0
}

continue-rebase-and-resolve() {
  local status choice delay select

  delay=0
  [[ "$1" =~ ^(-d|--delay)$ ]] && delay="$2" && shift 2

  select='left'
  [[ "$1" =~ ^(left|right)$ ]] && select="$1" && shift

  status=0
  choice=""

  while [[ $status -eq 0 ]]
  do
    IFS= read -r -N1 -p \
      "Do you want to continue the rebase and resolve conflicts? [y/N] " \
      choice
    echo 
    [[ ! "$choice" =~ ^[yY] ]] && break

    GIT_EDITOR=true git rebase --continue
    status=$?

    [[ $status -eq 128 ]] && \
      {
        printf "\nERROR: no rebase in progress\n"
        return 255
      }
    
    [[ $status -eq 1 ]] &&
      {
          sleep $delay
          resolve-conflicts "$select"
          status=$?
          printf "\n%s=%d\n" "resolve-conflicts status" $status
          :
      } ||
      {
        printf "\nRebase complete\n"
        break
      }
  done
}

# Call the function to initiate and continue git merge/rebase conflicts
# resolution using vim in headless mode with resolute.vim
continue-rebase-and-resolve
