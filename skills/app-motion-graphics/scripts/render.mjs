// Сцена → MP4 (Telegram показывает MP4 без звука как гифку) или стоп-кадр.
//
//   node render.mjs scene.html                       → scene.mp4
//   node render.mjs scene.html --lang en             → scene-en.mp4
//   node render.mjs scene.html --still 2500          → scene-still-2500.png
//   node render.mjs scene.html --w 960 --h 540 --fps 30 --ms 3000 --crf 22 --out x.mp4
//
// Сцена подключает seek.js: время выставляется руками, а не идёт само — поэтому
// каждый кадр детерминирован и рендер не зависит от скорости машины.
import { execFileSync } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, dirname, join, resolve } from 'node:path';
import { launch, parseArgs } from './browser.mjs';

const { pos, opt } = parseArgs(process.argv.slice(2));
if (!pos[0]) {
    console.error('usage: node render.mjs <scene.html> [--lang xx] [--still ms] [--w --h --fps --ms --crf --out]');
    process.exit(1);
}
const file = resolve(pos[0]);
const W = Number(opt.w ?? 1280);
const H = Number(opt.h ?? 720);
const FPS = Number(opt.fps ?? 25);
const MS = Number(opt.ms ?? 4800);
const name = basename(file, '.html') + (opt.lang ? `-${opt.lang}` : '');
const url = `file://${file}${opt.lang ? `?lang=${opt.lang}` : ''}`;

const browser = await launch();
const page = await browser.newPage({ viewport: { width: W, height: H } });
await page.goto(url);
await page.waitForLoadState('networkidle');
await page.evaluate(() => document.fonts.ready);
// Размер кадра из флагов — в переменные base.css, чтобы сцена не расходилась с видео.
await page.addStyleTag({ content: `:root{--w:${W}px;--h:${H}px;--dur:${MS}ms}` });
const hasSeek = await page.evaluate(() => typeof window.seek === 'function');
if (!hasSeek) throw new Error('В сцене нет window.seek — подключи seek.js');

if (opt.still !== undefined) {
    const ms = Number(opt.still === true ? MS / 2 : opt.still);
    await page.evaluate((t) => window.seek(t), ms);
    const out = opt.out ?? join(dirname(file), `${name}-still-${ms}.png`);
    await page.screenshot({ path: out });
    console.log(out);
} else {
    const frames = mkdtempSync(join(tmpdir(), 'frames-'));
    const total = Math.round((MS / 1000) * FPS);
    for (let i = 0; i < total; i += 1) {
        await page.evaluate((t) => window.seek(t), (i * 1000) / FPS);
        await page.screenshot({ path: join(frames, `${String(i).padStart(5, '0')}.png`) });
    }
    const out = opt.out ?? join(dirname(file), `${name}.mp4`);
    execFileSync('ffmpeg', [
        '-y', '-loglevel', 'error', '-framerate', String(FPS), '-i', join(frames, '%05d.png'),
        '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', String(opt.crf ?? 20), '-preset', 'slow',
        '-movflags', '+faststart', '-an', out,
    ]);
    rmSync(frames, { recursive: true, force: true });
    console.log(out);
}
await browser.close();
