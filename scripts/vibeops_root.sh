#!/usr/bin/env bash
# vibeops_root.sh — resolve the vibeops root directory in any runtime.
#
# Why this exists:
#   The vibeops scripts/ and references/ are a single shared source used by
#   both the Claude Code plugin and the Codex skills. Each runtime locates the
#   plugin/skill differently:
#     - Claude Code sets $CLAUDE_PLUGIN_ROOT to the installed plugin directory.
#     - Codex does NOT set any such variable, and its skill-bundled script path
#       resolution is unreliable (openai/codex#9226).
#
#   This helper gives every skill body ONE canonical way to find the root:
#   prefer $CLAUDE_PLUGIN_ROOT, otherwise compute the root from this file's own
#   location on disk. Because scripts live at <root>/scripts/, the root is the
#   parent of the directory containing this file.
#
# Usage:
#   # As a command — prints the absolute root path and exits:
#   ROOT="$(bash /abs/path/to/scripts/vibeops_root.sh)"
#   bash "$ROOT/scripts/detect_stack.sh" /path/to/project
#
#   # Or sourced — sets VIBEOPS_ROOT in the current shell:
#   source /abs/path/to/scripts/vibeops_root.sh
#   bash "$VIBEOPS_ROOT/scripts/leak_scan.sh" --all /path/to/project
#
# Output: absolute path to the vibeops root, on stdout. Nothing else.

# 1. Claude Code: trust the runtime-provided plugin root if present.
if [ -n "${CLAUDE_PLUGIN_ROOT:-}" ]; then
  VIBEOPS_ROOT="${CLAUDE_PLUGIN_ROOT%/}"
else
  # 2. Any other runtime (Codex, manual): derive from this file's real path.
  #    This file is <root>/scripts/vibeops_root.sh, so root = parent of script dir.
  _src="${BASH_SOURCE[0]:-$0}"
  _script_dir="$(cd "$(dirname "$_src")" >/dev/null 2>&1 && pwd)"
  VIBEOPS_ROOT="$(cd "$_script_dir/.." >/dev/null 2>&1 && pwd)"
  unset _src _script_dir
fi

export VIBEOPS_ROOT

# When executed (not sourced), print the root so callers can capture it.
# Detect sourcing: if $0 differs from this file, we were sourced.
if [ "${BASH_SOURCE[0]:-$0}" = "${0}" ]; then
  printf '%s\n' "$VIBEOPS_ROOT"
fi
