#!/usr/bin/env bash
# PostToolUse hook: напоминает обновить README.md фичи,
# когда Claude отредактировал .go-файл внутри internal/features/<name>/.
#
# Вход: JSON события хука на stdin (Claude Code PostToolUse).
# Поведение: если правился .go-файл фичи и её README.md не был затронут
# в этом же событии — вернуть additionalContext-напоминание (не блокируя).

set -euo pipefail

input="$(cat)"

# Достаём путь(и) отредактированного файла из tool_input (Edit/Write/MultiEdit).
# Без jq не полагаемся — грепаем file_path'ы. jq используем, если есть.
if command -v jq >/dev/null 2>&1; then
  paths="$(printf '%s' "$input" | jq -r '
    [.tool_input.file_path?,
     (.tool_input.edits[]?.file_path?)] | map(select(. != null)) | .[]' 2>/dev/null || true)"
else
  paths="$(printf '%s' "$input" | grep -oE '"file_path"[[:space:]]*:[[:space:]]*"[^"]+"' | sed -E 's/.*"file_path"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/' || true)"
fi

[ -z "${paths:-}" ] && exit 0

# Собираем фичи, чьи .go-файлы затронуты (кроме тестов/моков и самого README).
features=""
while IFS= read -r p; do
  [ -z "$p" ] && continue
  case "$p" in
    *internal/features/*.go)
      # исключаем тесты и моки — они не меняют публичное поведение
      case "$p" in *_test.go|*_mocks*.go) continue;; esac
      # вырезаем <name> из .../internal/features/<name>/...
      name="$(printf '%s' "$p" | sed -E 's#.*internal/features/([^/]+)/.*#\1#')"
      [ -n "$name" ] && features="$features $name"
      ;;
  esac
done <<< "$paths"

[ -z "${features// /}" ] && exit 0

# Уникализируем
uniq_features="$(printf '%s\n' $features | sort -u | tr '\n' ' ')"

msg="📝 Напоминание: ты изменил код фич(и): ${uniq_features}. Если поведение/эндпоинт/модель данных изменились — обнови internal/features/<name>/README.md (и docs/features-index.md при новой/удалённой фиче). Если затронут API-контракт — сверься с фронтом."

# PostToolUse: возвращаем additionalContext как подсказку, не блокируя.
if command -v jq >/dev/null 2>&1; then
  jq -n --arg m "$msg" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $m}}'
else
  # Фолбэк без jq: печатаем в stderr (попадёт в контекст как замечание).
  printf '%s\n' "$msg" >&2
fi

exit 0
