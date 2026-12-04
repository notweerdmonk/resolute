#!/usr/bin/env bash

#
# MIT License
#
# Copyright (c) 2026 notweerdmonk
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.
#

# resolute.bash
# notweerdmonk 2026

# Tracing and logging

log() {
  [[ ! -v LOGS_ENABLED || $LOGS_ENABLED -eq 0 ]] && return

  [[ $# -lt 2 ]] && return

  local func="$1"
  shift

  printf '%s: %s: %s:\n' "$scriptname" "$(date --iso-8601=seconds)" "$func"

  while [[ $# -gt 0 ]]
  do
    case "$1" in
      -a)
        shift
        declare -n varname="${1##[[:space:]]}"
        shift

        printf "  %s :\n" "${!varname}"

        for i in "${!varname[@]}"
        do
          printf "  %*s[%*d] : %s\n" 16 "${!varname}" 4 "$i" "${varname[$i]}"
        done
        ;;
      -A)
        shift
        declare -n varname="${1##[[:space:]]}"
        shift

        printf "  %s :\n" "${!varname}"

        for key in "${!varname[@]}"
        do
          printf "  %*s[%*s] : %s\n" 16 "${!varname}" 16 "$key" "${varname[$key]}"
        done
        ;;
      *)
        declare -n varname="${1##[[:space:]]}"
        shift

        printf "  %s : %s\n" "${!varname}" "$varname"
    esac
  done
}

trace_enable() {
  [[ ! -v TRACE_ENABLED || $TRACE_ENABLED -eq 0 ]] && {
    return
  }
  printf "+ trace_enable\n" >&2
  set -x
}

trace_disable() {
  { set +x; } 2>/dev/null
}

# Configuration variables

RESOLUTE_PLUGIN_PATH="${RESOLUTE_ROOT:-${BASH_SOURCE[@]}/..}"
RESOLUTE_VIM_PATH="${RESOLUTE_VIM_PATH:-./scripts/resolute.vim}"

RESOLUTE_AI_ENDPOINT_URL="${RESOLUTE_AI_ENDPOINT_URL:-}"
RESOLUTE_AI_MODEL="${RESOLUTE_AI_MODEL:-}"
RESOLUTE_AI_API_KEY="${RESOLUTE_AI_API_KEY:-}"

# Script path, directory and name
# Resolve the script's filename and directory.
scriptpath="$(realpath "${BASH_SOURCE[0]}")"
scriptdir="$(dirname "$scriptpath")"
scriptname="$(basename "$scriptpath")"

# Functions

# resolute-plugin-file
# Print the plugin file that vim should source, or nothing when it cannot be
# located. Resolution order:
#   1. $RESOLUTE_PLUGIN_FILE, when it is readable
#   2. $RESOLUTE_ROOT/plugin/resolute.vim, when it exists
#   3. <this script's directory>/../plugin/resolute.vim
#   4. <cwd>/plugin/resolute.vim
resolute-plugin-file() {
  local script_dir=''

  if [[ -n "${RESOLUTE_PLUGIN_FILE:-}" && -r "$RESOLUTE_PLUGIN_FILE" ]]; then
    printf '%s\n' "$RESOLUTE_PLUGIN_FILE"
    return 0
  fi

  if [[ -n "${RESOLUTE_ROOT:-}" && -f "$RESOLUTE_ROOT/plugin/resolute.vim" ]]
  then
    printf '%s\n' "$RESOLUTE_ROOT/plugin/resolute.vim"
    return 0
  fi

  # Sourced through process substitution, BASH_SOURCE[0] is /dev/fd/63.
  if [[ -n "${BASH_SOURCE[0]:-}" && "${BASH_SOURCE[0]}" != /dev/fd/* ]]
  then
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
    if [[ -n "$script_dir" && -f "$script_dir/../plugin/resolute.vim" ]]
    then
      printf '%s\n' "$script_dir/../plugin/resolute.vim"
      return 0
    fi
  fi

  if [[ -f ./plugin/resolute.vim ]]; then
    printf '%s\n' "$PWD/plugin/resolute.vim"
    return 0
  fi

  return 0
}

resolute-plugin-dir() {
  local script_path=''

  if [[ -n "${RESOLUTE_PLUGIN_PATH:-}" && -d "$RESOLUTE_PLUGIN_PATH" && -r "$RESOLUTE_PLUGIN_PATH" ]]; then
    printf '%s\n' "$RESOLUTE_PLUGIN_PATH"
    return 0
  fi

  if [[ -n "${RESOLUTE_ROOT:-}" && -d "$RESOLUTE_ROOT" ]]
  then
    printf '%s\n' "$RESOLUTE_ROOT"
    return 0
  fi

  # Sourced through process substitution, BASH_SOURCE[0] is /dev/fd/63.
  if [[ -n "${BASH_SOURCE[0]:-}" && "${BASH_SOURCE[0]}" != /dev/fd/* ]]
  then
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
    if [[ -n "$script_dir" && -d "$script_dir/.." ]]
    then
      printf '%s\n' "$script_dir/.."
      return 0
    fi
  fi

  printf '%s\n' "$PWD"

  return 0
}

git-resolve-vim() {
  local mode='left'
  local debug=0

  while [[ $# -ne 0 ]]
  do
    case "$1" in
      -d|--debug)
        ((++debug))
        shift
        ;;
      left|right|base|upstream|ai)
        mode="$1"
        shift
        ;;
      -*)
        printf 'Unknown option: %s\n' "$1"
        return 2
        ;;
      *)
        break
        ;;
    esac
  done

  if [[ -n "$debug" && ! "$debug" =~ ^[0-9]+$ ]]; then
    printf 'Unknown debug flag: %s\n' "$debug"
    return 2
  fi

  if [[ ! "$mode" =~ ^(left|right|base|upstream|ai)$ ]]; then
    printf 'Unknown mode: %s\n' "$mode"
    return 2
  fi

  if [[ $debug -gt 0 ]]; then
    LOGS_ENABLED=1
  fi

  local plugin
  local -a plugin_args=()
  plugin_path="$(resolute-plugin-dir)"
  plugin="$(resolute-plugin-file)"
  if [[ -n "$plugin_path" && -n "$plugin" ]]; then
    plugin_args+=(-c "set runtimepath^='$plugin_path'")
    plugin_args+=(-c "execute 'source ' . fnameescape('$plugin')")
  else
    plugin_args+=("-c \"set runtimepath^='$PWD'\"")
    plugin_args+=("-c 'runtime plugin/resolute.vim'")
  fi

  log git-resolve-vim plugin_path plugin -a plugin_args

  local -A ai_backend_shim_config
  ai_backend_shim_config["endpoint_url"]="$RESOLUTE_AI_ENDPOINT_URL"
  ai_backend_shim_config["model"]="$RESOLUTE_AI_MODEL"
  ai_backend_shim_config["api_key"]="$RESOLUTE_AI_API_KEY"

  local -a ai_backend_shim_vim_cmds
  for cfg in "${!ai_backend_shim_config[@]}"
  do
    [[ ${#ai_backend_shim_vim_cmds[@]} -ne 0 ]] && ai_backend_shim_vim_cmds+=(",")
    ai_backend_shim_vim_cmds+=("'$cfg': '${ai_backend_shim_config["$cfg"]}'")
  done

  log git-resolve-vim -a ai_backend_shim_vim_cmds

  local -a ai_backend_shim_vim_args=("let g:resolute_shim={")
  for cmd in "${ai_backend_shim_vim_cmds[@]}"
  do
    ai_backend_shim_vim_args+=("$cmd")
  done
  ai_backend_shim_vim_args+=("}")

  log git-resolve-vim -a ai_backend_shim_vim_args

  local vim_cmd="vim -Nu NONE -n"
  if [[ $debug -lt 2 ]]; then
    vim_cmd+=" -es"
  fi

  local -a vim_debug_cmds=()
  if [[ $debug -gt 1 ]]; then
    vim_debug_cmds+=(-c "set verbosefile=vim.log | set verbose=9")
  fi

  for f in "$@"; do
    printf "Launching vim resolve (%s) for %s\n" "$mode" "$f"
    local -a command=(
      env RESOLUTE_PLUGIN_FILE="\"$plugin\""
      $vim_cmd
      "${vim_debug_cmds[@]}"
      "${plugin_args[@]}"
      -c "${ai_backend_shim_vim_args[*]}"
      -c "edit $f"
      -c "call resolute#ResolveAllConflicts('$mode')"
      -c "write"
      -c "quit"
    )
    log git-resolve-vim -a command
    "${command[@]}"
    sleep 2
  done

  return 0
}

check-conflicts() {
  [[ $# -eq 0 ]] && return 255

  local add=0
  [[ "$1" =~ ^(-a|--add)$ ]] && add=1 && shift

  if ! grep -Eq '^(<{7,}|={7,}|>{7,}|\|{7,})([[:space:]].*)?$' -- "$@"
  then
    if [[ $add -ne 0 ]]; then
      git add -- "$@"
    fi
    return 0
  fi
  return 1
}

resolve-conflicts() {
  local select

  select='left'
  if [[ $# -ne 0 ]]; then
    select="$1"
    shift
  fi

  local gitstatus
  gitstatus="$(git status --porcelain=v1 -uno)"
  printf "\nGit status:\n%s\n\n" "$gitstatus"

  local conflicts
  mapfile -t conflicts < <(git diff --name-only --diff-filter=U)
  [[ ${#conflicts[@]} -eq 0 ]] && {
    printf "%s\n" "No conflicts to resolve"
    return 255
  }
  printf "%s" "Resolving conflicts for"
  printf "%s\n" "${conflicts[@]}\n"

  git-resolve-vim "$select" "${conflicts[@]}"
  echo

  set -x
  if ! check-conflicts --add "${conflicts[@]}"
  then
    printf "Conflicts not resolved\n"
    set +x
    return 1
  fi
  printf "\n%s\n" "Conflicts resolved for" "${conflicts[@]}"
  set +x
  return 0
}

continue-rebase-and-resolve() {
  local status choice delay select

  delay=0
  if [[ "$1" =~ ^(-d|--delay)$ ]]; then
    delay="$2"
    shift 2
  fi

  select='left'
  if [[ "$1" =~ ^(left|right|base|upstream|ai)$ ]]; then
    select="$1"
    shift
  fi

  status=0
  choice=""

  while [[ $status -eq 0 ]]; do
    IFS= read -r -N1 -p \
      "Do you want to continue the rebase and resolve conflicts? [y/N] " \
      choice
    echo
    if [[ ! "$choice" =~ ^[yY] ]]; then
      break
    fi

    printf "\nContinuing git rebase...\n"
    GIT_EDITOR=true git rebase --continue
    status=$?

    if [[ $status -eq 128 ]]; then
      printf "\nERROR: no rebase in progress\n"
      return 255
    fi

    if [[ $status -eq 1 ]]; then
      sleep "$delay"
      resolve-conflicts "$select"
      status=$?
      if [[ $status -ne 0 ]]; then
        return 1
      fi
      :
    else
      printf "\nRebase complete\n"
      break
    fi
  done
}

# Call the function to initiate and continue git merge/rebase conflicts
# resolution using vim in headless mode with resolute.vim
continue-rebase-and-resolve "$1"
