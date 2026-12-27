#!/usr/bin/env bash
# Ждёт GitHub Actions для коммита и делает смоук-проверку после деплоя.
# Запускать в фоне (Bash run_in_background) — по завершении Claude получит уведомление.
#
#   ship-wait.sh --sha <sha> [--repo owner/name] [--timeout-min 30] [--smoke URL [--expect TEXT] [--status 404]]...
#   ship-wait.sh --no-ci --settle-min 5 --smoke URL...   # хостинг катит сам (Render и т.п.), CI нет
#
# Коды выхода: 0 — CI зелёный и смоук прошёл; 1 — CI упал; 2 — смоук упал;
#              3 — таймаут; 4 — прогон для коммита так и не появился.
set -uo pipefail

SHA="" REPO="" TIMEOUT_MIN=30 SMOKE=() EXP=() STS=() NO_CI=0 SETTLE_MIN=0
while [ $# -gt 0 ]; do
  case "$1" in
    --sha) SHA="$2"; shift 2 ;;
    --repo) REPO="$2"; shift 2 ;;
    --timeout-min) TIMEOUT_MIN="$2"; shift 2 ;;
    --smoke) SMOKE+=("$2"); EXP+=(""); STS+=("2.."); shift 2 ;;
    --expect) [ ${#SMOKE[@]} -gt 0 ] || { echo "--expect ставится после своего --smoke" >&2; exit 64; }; EXP[$((${#EXP[@]}-1))]="$2"; shift 2 ;;
    --status) [ ${#SMOKE[@]} -gt 0 ] || { echo "--status ставится после своего --smoke" >&2; exit 64; }; STS[$((${#STS[@]}-1))]="$2"; shift 2 ;;
    --no-ci) NO_CI=1; shift ;;
    --settle-min) SETTLE_MIN="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 64 ;;
  esac
done
if [ $NO_CI = 0 ]; then
  [ -n "$SHA" ] || { echo "--sha обязателен" >&2; exit 64; }
  command -v gh >/dev/null || { echo "нужен gh CLI" >&2; exit 64; }
fi

R=(); [ -n "$REPO" ] && R=(-R "$REPO")
now() { TZ=Europe/Moscow date '+%H:%M:%S MSK'; }
start=$(date +%s); deadline=$((start + TIMEOUT_MIN * 60))
elapsed() { echo "$(( ($(date +%s) - start) / 60 ))м$(( ($(date +%s) - start) % 60 ))с"; }

ci_wait() {
echo "[$(now)] жду CI для ${SHA:0:8} (таймаут ${TIMEOUT_MIN}м)"

# 1. Дождаться, пока прогоны для коммита появятся (push-событие, до 4 минут).
ids=""
for _ in $(seq 1 24); do
  ids=$(gh run list ${R[@]+"${R[@]}"} --commit "$SHA" --event push --json databaseId --jq '.[].databaseId' 2>/dev/null | tr '\n' ' ')
  [ -n "${ids// /}" ] && break
  sleep 10
done
if [ -z "${ids// /}" ]; then
  echo "[$(now)] прогонов CI для ${SHA:0:8} нет. Пуш дошёл? Ветка запускает workflow?"
  exit 4
fi
echo "[$(now)] прогоны: $ids"

# 2. Ждать, пока все прогоны завершатся. Печатать только смену статуса.
last=""
while :; do
  all_done=1; failed=""; line=""
  for id in $ids; do
    j=$(gh run view ${R[@]+"${R[@]}"} "$id" --json status,conclusion,workflowName,jobs 2>/dev/null) || { all_done=0; continue; }
    st=$(jq -r .status <<<"$j"); co=$(jq -r '.conclusion // ""' <<<"$j"); wf=$(jq -r .workflowName <<<"$j")
    cur=$(jq -r '[.jobs[] | select(.status=="in_progress") | .name] | join(", ")' <<<"$j")
    line+="$wf: $st${co:+/$co}${cur:+ [$cur]}; "
    [ "$st" = completed ] || all_done=0
    [ "$st" = completed ] && [ "$co" != success ] && [ "$co" != skipped ] && failed+="$id "
  done
  [ "$line" != "$last" ] && { echo "[$(now)] +$(elapsed) $line"; last="$line"; }
  if [ -n "$failed" ]; then
    for id in $failed; do
      echo; echo "=== упавшие джобы прогона $id ==="
      gh run view ${R[@]+"${R[@]}"} "$id" --json jobs --jq '.jobs[] | select(.conclusion=="failure") | "- \(.name): " + ([.steps[] | select(.conclusion=="failure") | .name] | join(", "))'
      log=$(gh run view ${R[@]+"${R[@]}"} "$id" --log-failed 2>/dev/null | sed -E $'s/\x1b\\[[0-9;]*m//g; s/^[^\t]*\t[^\t]*\t[0-9TZ:.-]+ //')
      echo "--- строки с ошибками ---"
      grep -E -i '(FAIL|✗|×|error|exception|assert|expected|panic|exit code [1-9])' <<<"$log" | grep -v -E '✓' | head -40
      echo "--- хвост лога ---"
      tail -25 <<<"$log"
    done
    echo "[$(now)] CI УПАЛ за $(elapsed)"
    exit 1
  fi
  [ $all_done = 1 ] && break
  [ "$(date +%s)" -ge $deadline ] && { echo "[$(now)] ТАЙМАУТ: CI идёт дольше ${TIMEOUT_MIN}м"; exit 3; }
  sleep 20
done
echo "[$(now)] CI зелёный за $(elapsed)"
}

if [ $NO_CI = 1 ]; then
  echo "[$(now)] CI нет, жду ${SETTLE_MIN}м, пока хостинг выкатит"
  sleep $((SETTLE_MIN * 60))
else
  ci_wait
fi

# 3. Смоук: контейнер мог ещё перезапускаться — до 5 попыток с паузой.
rc=0
for ((k=0; k<${#SMOKE[@]}; k++)); do
  u=${SMOKE[$k]}; EXPECT=${EXP[$k]}; WANT=${STS[$k]}; ok=0
  for i in 1 2 3 4 5; do
    body=$(curl -sS -m 10 -w $'\n%{http_code}' "$u" 2>&1); code=${body##*$'\n'}; body=${body%$'\n'*}
    if [[ "$code" =~ ^($WANT)$ ]] && { [ -z "$EXPECT" ] || grep -q -- "$EXPECT" <<<"$body"; }; then ok=1; break; fi
    sleep 15
  done
  if [ $ok = 1 ]; then echo "смоук OK  $code $u  ${body:0:160}"
  else echo "смоук FAIL $code $u  ${body:0:300}"; rc=2; fi
done
[ $rc = 0 ] && echo "[$(now)] ВЫКАЧЕНО${SHA:+: ${SHA:0:8}}, всего $(elapsed)" || echo "[$(now)] деплой прошёл, но смоук упал"
exit $rc
