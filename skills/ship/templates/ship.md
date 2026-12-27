# Ship config — <проект>

Читается скиллом `/ship`. Держи коротким и актуальным.

## Куда пушить
- Целевая ветка: `<main|develop>`. Push = деплой на `<прод|дев>`.
- Команда: `git push origin <ветка>` (или `git push origin HEAD:main` без PR).
- PR нужен? `<да/нет>`.

## Проверки до пуша
```bash
<pnpm typecheck && pnpm lint && pnpm test>
```

## CI
- Провайдер: GitHub Actions (`.github/workflows/<file>.yml`) | GitLab CI.
- Обычная длительность: ~<N> мин. Таймаут для ship-wait: <N*2> мин.

## Смоук после деплоя
- `<https://…/healthz>` — ожидаем 2xx`<, тело содержит "ok">`.
- Экран для verify-ui на проде: `<https://…>`.

## Ограничения
- <окна, когда нельзя катить; кого предупредить>

## Откат
- `<gh workflow run rollback.yml -f sha=<sha8>>` — только по явному «да».
