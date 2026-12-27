# Скины, эмблемы, иконки

Предметы коллекции и награды делаются в два слоя: **3D-эмблема** (three.js, рендер в
PNG с прозрачным фоном) + **плоская рамка/фон** (SVG). Собираются в браузере и снимаются
скриншотом — без графических редакторов.

## 1. 3D-эмблема (three.js headless)

`render.html` с importmap на `three`, `scene.js` читает параметры из URL
(`?tier=gold&size=1024&view=front`), строит сцену и кладёт результат в
`window.__png = renderer.domElement.toDataURL()` + `window.__done = true`.
Снимает Playwright: `wait_for_function('window.__done===true')` → base64 → файл.

Что делает эмблему «дорогой»:

- `renderer.toneMapping = ACESFilmicToneMapping`, exposure ~0.9, `outputColorSpace = SRGB`;
- окружение `RoomEnvironment` через `PMREMGenerator` — металл без него мёртвый;
- свет: ключевой тёплый слева-сверху (2.2), холодный контровой справа-снизу (1.4), слабый ambient;
- камера с узким FOV (~24°) издалека — меньше перспективных искажений, «предметная» съёмка;
- материалы `MeshPhysicalMaterial`:
  - металл: `metalness 1, roughness .14–.26, clearcoat .4`;
  - эмаль: `metalness 0, roughness .32, clearcoat 1`;
  - кристалл: `roughness .06, iridescence .8, sheen .4`, лёгкий emissive;
- формы — `THREE.Shape` из безье (щит, звезда, лист, перо, корона) → `ExtrudeGeometry`
  с фаской (`bevelEnabled`, маленький `bevelSize`), `mergeVertices` + `computeVertexNormals`;
- палитра рангов — таблица `{ metal, enamel, enamel2, ivory, gem, … }`, ранг выше —
  больше деталей (лавры 4→8, крылья, звезда → камень → корона).

Headless WebGL на macOS/CI: запуск Chromium с
`--use-gl=angle --use-angle=swiftshader --enable-unsafe-swiftshader --ignore-gpu-blocklist`.
Сцену отдавай через `python3 -m http.server` (importmap не работает с `file://`).

## 2. Рамка и фон (SVG, генерация скриптом)

Генерируй SVG из Python/JS по таблице рангов `(тёмный, основной, светлый, металл-светлый,
металл-тёмный, [узоры])`:

- фон — диагональный `linearGradient` основной→тёмный→основной;
- узоры слоями с низкой непрозрачностью (.09–.22): решётка, мелкие значки, лучи из центра,
  гильош (повёрнутые эллипсы + концентрические круги), фасеты, звёзды (`random.seed` —
  чтобы перерендер был одинаковым);
- радиальное свечение за эмблемой;
- рамка «металлом» — `linearGradient` с 5 стопами светлый/тёмный вперемешку, 2–3 вложенные
  `rect rx`; у высших рангов — двойная;
- уголки — значок, залитый тем же металлом;
- эмблема — `<image href="data:image/png;base64,…">`, предварительно обрезанная по `getbbox()`.

Снимок: `page.set_content(svg)` → `screenshot(omit_background=True, clip=…)` с
`device_scale_factor=2`.

## 3. Экспорт

- Мастер — PNG 2× (например, 720×1008 для карточки 360×504).
- В приложение — **WebP**: `id.webp` (полный, для наград/коллекции, грузить лениво) и
  `id@s.webp` (маленький, для списков). Ориентир: маленькие ≈ 10 КБ штука.
  `cwebp -q 82 in.png -o out.webp` или `sharp`.
- Элемент из HTML-витрины с прозрачным фоном: `shot.mjs page.html out.png --el .item --scale 2`
  (скрипт сам снимает фон и тени).

## 4. Упаковка

Набор отдаётся папкой/архивом:
```
<name>/
  index.html            витрина: все варианты, размеры, примерка «в интерфейсе»
  <name>.css / .js      переносимые компоненты
  assets/…/*.webp       готовые к вшиванию
  source/png            мастера
  source/render         scene.js, render.html, shoot.py, gen_*.py — чтобы перерендерить
  README.md             разметка, каталог id, вес, правила производительности
```
Исходники обязательно рядом: через месяц попросят «ещё один ранг» или «праздничную версию».
