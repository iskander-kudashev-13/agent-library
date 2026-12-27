# Анимации внутри приложения

Мини-аппы живут в WebView (мессенджеры, in-app браузеры) на слабых Android. Отсюда правила:

- Анимируем **только `transform` и `opacity`**. `box-shadow`, `filter: blur`, `background`,
  `width/height/top/left` в цикле — лаги и разряд батареи. Свечение «дышит» через
  `opacity`/`scale` отдельного слоя `::before` с готовым градиентом.
- `will-change: transform, opacity` — только на том, что реально летит, и не на сотне элементов.
- Каждая анимация выключается под `@media (prefers-reduced-motion: reduce)` —
  элемент просто стоит в конечном состоянии.
- Для длинных списков — «тихий» модификатор (`--still`), без бесконечных циклов.
- Если пользователь свернул вкладку и вернулся — не проигрывай «прошлые» анимации
  (появление, полёт монет): показывай конечное состояние.
- Тайминги: ui-переходы 150–250 мс; события (монеты улетели в баланс, награда к
  пользователю) — медленнее, 500–700 мс со сдвигом 100–120 мс, чтобы глаз успел
  проследить, «чьё куда уехало». «+N» держится ~1.8 с.
- Easing — переменные проекта (`--ease`, `--app-ease: cubic-bezier(.2,.7,.2,1)`), не
  разные кривые в каждом файле.

## Рецепты

Все — CSS. Значения подобраны и проверены в продакшене.

### Появление и награда
```css
.up  { animation: up 700ms cubic-bezier(.2,.8,.2,1) both; }
@keyframes up { from { opacity: 0; transform: translateY(40px); } }

.pop { animation: pop 800ms cubic-bezier(.3,1.6,.5,1) both; }
@keyframes pop { from { opacity: 0; transform: scale(.4); } }
```
Ступенька — `style="animation-delay: …"` или `--i` × 80 мс: `animation-delay: calc(var(--i) * 80ms)`.

### Переворот карточки / получение предмета
```css
.flip { perspective: calc(var(--w) * 6); }
.flip-in { position: absolute; inset: 0; transform-style: preserve-3d; }
.flip-in img { position: absolute; inset: 0; backface-visibility: hidden; }
.flip-in img.back { transform: rotateY(180deg); }
.flip.is-play .flip-in { animation: flip .8s cubic-bezier(.5,0,.2,1.15) both; }
@keyframes flip { from { transform: rotateY(-180deg) scale(.9); } 70% { transform: rotateY(12deg) scale(1.04); } }
```
Перелёт за 0° на 12° и возврат — ощущение «веса».

### Блик (foil) по карточке, баннеру, предмету
```css
.foil { position: relative; overflow: hidden; }
.foil::after { content: ''; position: absolute; inset: -20% -70%; pointer-events: none;
  background: linear-gradient(105deg, transparent 42%, #fff5 50%, transparent 58%);
  transform: translateX(-60%); animation: foil 3.2s 1s ease-in-out infinite; }
@keyframes foil { 0%, 55% { transform: translateX(-60%); } 100% { transform: translateX(60%); } }
```
Пауза 55% цикла важна: блик раз в 3 с — дорого; непрерывный — дёшево.

### Прилёт (карточка прилетает на место)
```css
.drop { animation: drop .5s cubic-bezier(.2,1.2,.4,1) both; }
@keyframes drop { from { opacity: 0; transform: translateY(-40px) rotate(-30deg) scale(.8); } }
```

### Полёт к цели (монеты в баланс, товар в корзину)
Цель передаём переменными — один keyframe на все направления:
```css
.fly { transform: translateX(-50%); animation: fly 520ms var(--ease) both; }
@keyframes fly { 85% { opacity: 1; } to { transform: translate(calc(-50% + var(--dx)), var(--dy)); opacity: 0; } }
```
`--dx/--dy` считает JS из `getBoundingClientRect()` источника и цели.

### Счётчик суммы
JS, не CSS: `requestAnimationFrame`, easeOutCubic `1 - (1-p)**3`, 600–900 мс,
`font-variant-numeric: tabular-nums`, чтобы цифры не прыгали по ширине.

### Рамка/обводка аватара по рангам (сегментное кольцо)
```css
.ring { inset: 3%; border-radius: 50%;
  background: repeating-conic-gradient(from 8deg, var(--t) 0 21deg, var(--edge) 21deg 30deg);
  mask: radial-gradient(closest-side, transparent 76%, #000 77.5%, #000 98%, transparent 100%); }
```
Лестница «дороже → живее»: статично → кольцо вращается (9 с) → + искра по орбите
(3.2 с) → + блёстки и «дышащее» свечение → переливы `conic-gradient` и корона.
Ранг задаётся `data-ring="gold"` и переменными `--t`, `--t-l` — перекраска одной строкой.

### Живой фон события
Искры `.spark` (крест из двух полосок + радиальная точка, `scale .3→1.2 rotate 45°`, 1.4 с);
мерцание звёзд — неподвижный `background-image` из `radial-gradient` точек + один слой
с `opacity`-циклом; летучие объекты — `offset`/`translate` по длинному циклу 16–25 с с
разными `animation-delay`, чтобы не шли строем; машущие крылья — `scaleY(.55)` 0.3 с `alternate`.

### Карточка с собственным оттенком
Карточка задаёт `--tone` классом уровня, а заливка, обводка, свечение и кнопка пишутся
общими правилами через `color-mix(in srgb, var(--tone) 30%, transparent)`.
Перекраска события — одна строка, а не шесть правил.

## Витрина перед вшиванием

Новый набор анимаций (рамки, скины, сцена награды) сначала собери отдельной
HTML-витриной: все варианты, размеры, «в профиле/в списке», переключатель
reduced-motion. Отдай архивом или артефактом владельцу → после «ок» переноси в
компоненты. Витрина = документация: README с разметкой и весом ассетов.
