#!/usr/bin/env bash
# PostToolUse: напоминает про аудит и тесты, когда правится код учёта.
#
# Зачем: ошибки учёта не видны при последовательном чтении кода —
# идемпотентность и гонки проявляются только под нагрузкой. Напоминание
# срабатывает всегда, в отличие от правила в CLAUDE.md, которое может
# не дожить до конца длинной сессии.
#
# Выход: additionalContext. НЕ блокирует.

set -uo pipefail

input="$(cat)"

if command -v jq >/dev/null 2>&1; then
    paths="$(printf '%s' "$input" | jq -r '
        [.tool_input.file_path?, (.tool_input.edits[]?.file_path?)]
        | map(select(. != null)) | .[]' 2>/dev/null || true)"
else
    paths="$(printf '%s' "$input" \
        | grep -oE '"file_path"[[:space:]]*:[[:space:]]*"[^"]+"' \
        | sed -E 's/.*"file_path"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/' || true)"
fi

[ -z "${paths:-}" ] && exit 0

# Что считаем кодом учёта: кошелёк, схема базы, транзакции.
# Тесты исключаем — они и есть та работа, о которой напоминаем.
hits=""
while IFS= read -r p; do
    [ -z "$p" ] && continue

    case "$p" in
        *.test.ts|*.spec.ts) continue ;;
    esac

    case "$p" in
        */features/wallet/*|*/db/schema.sql|*/db/tx.ts)
            hits="$hits $(basename "$p")"
            ;;
    esac
done <<< "$paths"

[ -z "${hits// /}" ] && exit 0

files="$(printf '%s\n' $hits | sort -u | tr '\n' ' ')"

msg="💰 Тронут код учёта: ${files}

Прежде чем считать работу законченной:
• Плечи операции сходятся в ноль, сумма ВСЕХ балансов = 0
• У команды есть operationId — на намерение, не на HTTP-попытку
• Достаточность средств держит CHECK базы, а не проверка в коде
• Есть конкурентный тест: Promise.all, а не цикл

Вызови агента ledger-auditor — эти ошибки не видны при чтении кода."

if command -v jq >/dev/null 2>&1; then
    jq -n --arg m "$msg" \
        '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $m}}'
else
    printf '%s\n' "$msg" >&2
fi

exit 0
