#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Install or verify the issue orchestration files.

Usage:
  ./install.sh          copy agents, commands, skills, and helper to target paths
  ./install.sh --check  verify installed files, permissions, and helper allow rule
  ./install.sh --help   show this help

Target paths follow the standard OpenCode and agent-skill locations:
  ~/.config/opencode/agents/
  ~/.config/opencode/commands/
  ~/.agents/skills/
  ~/.local/bin/
EOF
}

mode="install"
case "${1:-}" in
  "") ;;
  --check) mode="check" ;;
  -h | --help)
    usage
    exit 0
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

if [[ $# -gt 1 ]]; then
  usage >&2
  exit 2
fi

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
skills_dir="${HOME}/.agents/skills"
bin_dir="${HOME}/.local/bin"
config_file="${config_dir}/opencode.jsonc"
failures=0

sync_file() {
  local src="$1"
  local dest="$2"
  local file_mode="$3"

  if [[ "$mode" == "check" ]]; then
    if [[ ! -f "$dest" ]]; then
      echo "missing: $dest" >&2
      failures=$((failures + 1))
    elif ! cmp -s "${repo_dir}/${src}" "$dest"; then
      echo "out of date: $dest" >&2
      failures=$((failures + 1))
    elif [[ "$file_mode" == "755" && ! -x "$dest" ]]; then
      echo "not executable: $dest" >&2
      failures=$((failures + 1))
    fi
  else
    install -D -m "$file_mode" "${repo_dir}/${src}" "$dest"
  fi
}

sync_file "commands/implement-issues.md" \
  "${config_dir}/commands/implement-issues.md" 644
sync_file "commands/plan-issues.md" \
  "${config_dir}/commands/plan-issues.md" 644
sync_file "commands/create-issues.md" \
  "${config_dir}/commands/create-issues.md" 644
sync_file "agents/impl-lead.md" \
  "${config_dir}/agents/impl-lead.md" 644
sync_file "agents/issue-implementer.md" \
  "${config_dir}/agents/issue-implementer.md" 644
sync_file "agents/plan-lead.md" \
  "${config_dir}/agents/plan-lead.md" 644
sync_file "agents/issue-planner.md" \
  "${config_dir}/agents/issue-planner.md" 644
sync_file "agents/create-lead.md" \
  "${config_dir}/agents/create-lead.md" 644
sync_file "agents/issue-creator.md" \
  "${config_dir}/agents/issue-creator.md" 644
sync_file "skills/impl-issue/SKILL.md" \
  "${skills_dir}/impl-issue/SKILL.md" 644
sync_file "skills/plan-issue/SKILL.md" \
  "${skills_dir}/plan-issue/SKILL.md" 644
sync_file "skills/create-issue/SKILL.md" \
  "${skills_dir}/create-issue/SKILL.md" 644
sync_file "skills/commit-issue/SKILL.md" \
  "${skills_dir}/commit-issue/SKILL.md" 644
sync_file "skills/publish-plan/SKILL.md" \
  "${skills_dir}/publish-plan/SKILL.md" 644
sync_file "skills/publish-issue/SKILL.md" \
  "${skills_dir}/publish-issue/SKILL.md" 644
sync_file "bin/opencode-batch-edit" \
  "${bin_dir}/opencode-batch-edit" 755

has_allow_rule() {
  awk '
    BEGIN { in_entry = 0; has_resource = 0; has_allow = 0; found = 0 }
    {
      if (!in_entry && $0 ~ /^[[:space:]]*\{/) {
        in_entry = 1
        has_resource = 0
        has_allow = 0
      }
      if (in_entry) {
        if ($0 ~ /"resource"[[:space:]]*:[[:space:]]*"opencode-batch-edit \*"/) {
          has_resource = 1
        }
        if ($0 ~ /"effect"[[:space:]]*:[[:space:]]*"allow"/) {
          has_allow = 1
        }
        if ($0 ~ /\}/) {
          if (has_resource && has_allow) {
            found = 1
          }
          in_entry = 0
        }
      }
    }
    END { exit !found }
  ' "$1"
}

if [[ "$mode" == "check" ]]; then
  if [[ ! -f "$config_file" ]]; then
    echo "missing: $config_file" >&2
    failures=$((failures + 1))
  elif ! has_allow_rule "$config_file"; then
    echo "missing allow rule for opencode-batch-edit in: $config_file" >&2
    failures=$((failures + 1))
  fi
  if [[ $failures -ne 0 ]]; then
    exit 1
  fi
  echo "installation verified"
else
  if [[ -f "$config_file" ]] && ! has_allow_rule "$config_file"; then
    echo "note: add {\"action\": \"shell\", \"resource\": \"opencode-batch-edit *\", \"effect\": \"allow\"} to $config_file" >&2
  fi
  echo "installation complete"
fi
