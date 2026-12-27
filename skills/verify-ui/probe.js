// verify-ui probe. Вставь целиком в javascript_tool / browser_evaluate, заполнив SPEC.
// Возвращает JSON с проблемами, которых не видно на глаз по одному скриншоту.
(async (SPEC = {
  visible: [],   // селекторы, которые ДОЛЖНЫ быть видны, например '.banner', '#checkout'
  hidden: [],    // селекторы, которые НЕ должны быть видны (скрыли по просьбе)
  animated: [],  // селекторы, у которых ДОЛЖНА идти анимация/transition
  text: {},      // { '.btn-claim': 'Забрать' } — ожидаемый текст (подстрока)
}) => {
  const vw = innerWidth, vh = innerHeight;
  const isShown = (el) => {
    if (!el || !el.isConnected) return false;
    const s = getComputedStyle(el), r = el.getBoundingClientRect();
    if (s.display === 'none' || s.visibility === 'hidden' || +s.opacity === 0) return false;
    if (r.width < 1 || r.height < 1) return false;
    for (let p = el.parentElement; p; p = p.parentElement) {
      const ps = getComputedStyle(p);
      if (ps.display === 'none' || ps.visibility === 'hidden' || +ps.opacity === 0) return false;
    }
    return true;
  };
  const label = (el) => {
    const id = el.id ? '#' + el.id : '';
    const cls = typeof el.className === 'string' && el.className.trim() ? '.' + el.className.trim().split(/\s+/).slice(0, 2).join('.') : '';
    return el.tagName.toLowerCase() + id + cls;
  };
  const out = { viewport: `${vw}x${vh}`, url: location.href, problems: [], checks: [] };
  const fail = (m) => out.problems.push(m), ok = (m) => out.checks.push('ok: ' + m);

  // 1. Заданные проверки
  for (const sel of SPEC.visible) {
    const els = [...document.querySelectorAll(sel)];
    if (!els.length) fail(`visible: ${sel} — элемента нет в DOM`);
    else if (!els.some(isShown)) fail(`visible: ${sel} — есть в DOM, но не виден`);
    else ok(`visible ${sel}`);
  }
  for (const sel of SPEC.hidden) {
    const shown = [...document.querySelectorAll(sel)].filter(isShown);
    shown.length ? fail(`hidden: ${sel} — всё ещё виден (${shown.length} шт.)`) : ok(`hidden ${sel}`);
  }
  for (const [sel, txt] of Object.entries(SPEC.text)) {
    const el = [...document.querySelectorAll(sel)].find(isShown) || document.querySelector(sel);
    !el ? fail(`text: ${sel} — нет элемента`)
      : el.textContent.includes(txt) ? ok(`text ${sel}`)
      : fail(`text: ${sel} — «${el.textContent.trim().slice(0, 60)}», ждали «${txt}»`);
  }
  // Анимации: ждём кадр, чтобы стартовали те, что запускаются при появлении
  await new Promise((r) => setTimeout(r, 600));
  const anims = document.getAnimations();
  for (const sel of SPEC.animated) {
    const els = [...document.querySelectorAll(sel)];
    if (!els.length) { fail(`animated: ${sel} — нет элемента`); continue; }
    const running = anims.filter((a) => els.some((e) => a.effect?.target && (e === a.effect.target || e.contains(a.effect.target))) && a.playState === 'running');
    const declared = els.some((e) => { const s = getComputedStyle(e); return s.animationName !== 'none' || parseFloat(s.transitionDuration) > 0; });
    running.length ? ok(`animated ${sel}: ${[...new Set(running.map((a) => a.animationName || a.constructor.name))].join(', ')}`)
      : fail(`animated: ${sel} — анимация не идёт (${declared ? 'объявлена в CSS, но не запущена: класс/keyframes/prefers-reduced-motion?' : 'в CSS не объявлена вовсе'})`);
  }

  // 2. Общие проблемы вёрстки
  if (document.documentElement.scrollWidth > vw + 1) fail(`горизонтальный скролл страницы: ширина ${document.documentElement.scrollWidth} > ${vw}`);
  const all = [...document.body.querySelectorAll('*')].filter(isShown);
  const offscreen = [], clipped = [], tiny = [];
  for (const el of all) {
    const r = el.getBoundingClientRect(), s = getComputedStyle(el);
    if (r.right > vw + 2 && s.position !== 'fixed' && !el.closest('[class*=scroll],[class*=carousel],[class*=slider]')) offscreen.push(label(el));
    const hasText = [...el.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim());
    if (hasText && el.scrollWidth > el.clientWidth + 1 && (s.overflow === 'hidden' || s.overflowX === 'hidden') && s.textOverflow !== 'ellipsis') clipped.push(`${label(el)} «${el.textContent.trim().slice(0, 30)}»`);
    if (hasText && parseFloat(s.fontSize) < 10) tiny.push(`${label(el)} ${s.fontSize}`);
  }
  if (offscreen.length) fail(`вылезает за правый край: ${offscreen.slice(0, 8).join(', ')}`);
  if (clipped.length) fail(`текст обрезан без многоточия: ${clipped.slice(0, 8).join(', ')}`);
  if (tiny.length) fail(`шрифт < 10px: ${tiny.slice(0, 5).join(', ')}`);
  const broken = [...document.images].filter((i) => isShown(i) && i.complete && i.naturalWidth === 0).map((i) => i.currentSrc || i.src);
  if (broken.length) fail(`битые картинки: ${broken.slice(0, 6).join(', ')}`);
  // Наложение кнопок/ссылок друг на друга
  const taps = all.filter((e) => e.matches('button,a,[role=button],input,select'));
  for (let i = 0; i < taps.length && out.problems.length < 40; i++) for (let j = i + 1; j < taps.length; j++) {
    if (taps[i].contains(taps[j]) || taps[j].contains(taps[i])) continue;
    const a = taps[i].getBoundingClientRect(), b = taps[j].getBoundingClientRect();
    const ix = Math.min(a.right, b.right) - Math.max(a.left, b.left), iy = Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top);
    if (ix > 4 && iy > 4) { fail(`кнопки перекрываются: ${label(taps[i])} и ${label(taps[j])}`); break; }
  }
  out.runningAnimations = anims.filter((a) => a.playState === 'running').length;
  out.verdict = out.problems.length ? 'FAIL' : 'PASS';
  return out;
})();
