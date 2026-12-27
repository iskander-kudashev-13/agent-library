#!/usr/bin/env bash
# PostToolUse: прогоняет tsc по пакету, в котором только что правили .ts/.tsx.
#
# Зачем: контракт в этом монорепо — код. Правка типа в packages/contract
# ломает оба приложения, и ловить это на коммите поздно. tsc отвечает
# за секунды и даёт точную строку, поэтому дешевле проверить сразу.
#
# Вход:  JSON события хука на stdin.
# Выход: additionalContext с ошибками. НЕ блокирует — агент решает сам.
#        Блокирующий гейт мешал бы промежуточным состояниям, когда файл
#        уже создан, а импорт к нему ещё не дописан.

set -uo pipefail

input="$(cat)"

# Путь правленого файла. jq есть не всегда — держим grep-фолбэк.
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

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"

# Определяем пакеты: apps/<name> и packages/<name>. Один и тот же пакет
# правится пачкой файлов — проверяем каждый один раз.
pkgs=""
while IFS= read -r p; do
    [ -z "$p" ] && continue

    case "$p" in
        *.ts|*.tsx) ;;
        *) continue ;;
    esac

    rel="${p#"$root"/}"

    case "$rel" in
        apps/*/*|packages/*/*)
            pkgs="$pkgs $(printf '%s' "$rel" | cut -d/ -f1-2)"
            ;;
    esac
done <<< "$paths"

[ -z "${pkgs// /}" ] && exit 0

report=""
for pkg in $(printf '%s\n' $pkgs | sort -u); do
    dir="$root/$pkg"
    [ -f "$dir/tsconfig.json" ] || continue

    # Именно tsc, а не pnpm-скрипт: у пакетов разные имена скриптов
    # (typecheck, build), а tsc --noEmit одинаков везде.
    if ! out="$(cd "$dir" && npx --no-install tsc --noEmit 2>&1)"; then
        # Первые строки: полный вывод tsc бывает на сотни строк и
        # вытеснит из контекста то, ради чего хук и звали.
        report="$report
── $pkg ──
$(printf '%s' "$out" | grep -E 'error TS' | head -15)"
    fi
done

[ -z "${report// /}" ] && exit 0

msg="🔴 tsc нашёл ошибки типов после правки:
$report

Почини до того, как двигаться дальше: в этом монорепо типы общие, и
ошибка в packages/contract ломает оба приложения."

if command -v jq >/dev/null 2>&1; then
    jq -n --arg m "$msg" \
        '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $m}}'
else
    printf '%s\n' "$msg" >&2
fi

exit 0
