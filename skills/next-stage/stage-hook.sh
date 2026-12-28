#!/usr/bin/env bash
# SessionStart, matcher "compact": после второго сжатия напоминает закрыть этап через next-stage.
# Только добавляет подсказку для Claude, ничего не блокирует и не меняет.
set -uo pipefail
input="$(cat)"
command -v jq >/dev/null 2>&1 || exit 0
t="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
[ -n "$t" ] && [ -f "$t" ] || exit 0
n="$(grep -c '"isCompactSummary":true' "$t" 2>/dev/null || true)"
[ "${n:-0}" -ge "${NEXT_STAGE_AFTER:-2}" ] || exit 0
jq -n --arg n "$n" '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:
("Эта сессия сжималась уже " + $n + " раз(а), детали теряются. Доведи текущую задачу до конца. Следующую большую задачу здесь не начинай: закрой этап скиллом next-stage и продолжи в новой сессии.")}}'
