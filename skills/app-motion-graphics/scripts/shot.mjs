// HTML → PNG: баннер, превью, картинка к пушу или предмет из витрины.
//
//   node shot.mjs banner.html banner.png --w 1280 --h 720 [--scale 2] [--at 2500]
//   node shot.mjs items.html gold@2x.png --el .item:nth-of-type(3) --scale 2
//
// --el снимает один элемент с прозрачным фоном (тени и фон страницы гасятся);
// --at выставляет время анимации, если страница подключает seek.js.
import { resolve } from 'node:path';
import { launch, parseArgs } from './browser.mjs';

const { pos, opt } = parseArgs(process.argv.slice(2));
const [file, out] = pos;
if (!file || !out) {
    console.error('usage: node shot.mjs <page.html> <out.png> [--w --h --scale --el selector --at ms]');
    process.exit(1);
}
const browser = await launch();
const page = await browser.newPage({
    viewport: { width: Number(opt.w ?? 1280), height: Number(opt.h ?? 720) },
    deviceScaleFactor: Number(opt.scale ?? 1),
});
await page.goto(`file://${resolve(file)}`);
await page.waitForLoadState('networkidle');
await page.evaluate(() => document.fonts.ready);
if (opt.at !== undefined) await page.evaluate((t) => window.seek?.(t), Number(opt.at));

if (opt.el) {
    await page.addStyleTag({ content: 'html,body{background:transparent!important}' });
    await page.locator(opt.el).first().screenshot({ path: out, omitBackground: true });
} else {
    await page.screenshot({ path: out });
}
console.log(out);
await browser.close();
