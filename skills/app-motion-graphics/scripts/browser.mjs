// Общий запуск Chromium для render/shot: playwright-core без своего браузера
// берёт тот, что скачан `npx playwright install chromium`, либо системный Chrome.
import { existsSync, readdirSync } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';

const { chromium } = await import('playwright-core').catch(() => import('playwright'));

function findChromium() {
    if (process.env.CHROMIUM_PATH) return process.env.CHROMIUM_PATH;
    const caches = [join(homedir(), 'Library/Caches/ms-playwright'), join(homedir(), '.cache/ms-playwright')];
    for (const dir of caches) {
        if (!existsSync(dir)) continue;
        const builds = readdirSync(dir).filter((d) => /^chromium-\d+$/.test(d)).sort().reverse();
        for (const b of builds) {
            for (const tail of [
                'chrome-mac/Chromium.app/Contents/MacOS/Chromium',
                'chrome-mac-arm64/Chromium.app/Contents/MacOS/Chromium',
                'chrome-linux/chrome',
                'chrome-linux64/chrome',
            ]) {
                const p = join(dir, b, tail);
                if (existsSync(p)) return p;
            }
        }
    }
    const chrome = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
    return existsSync(chrome) ? chrome : undefined;
}

export async function launch(args = []) {
    return chromium.launch({ executablePath: findChromium(), args });
}

// --key value → { key: value }; флаги без значения → true.
export function parseArgs(argv) {
    const pos = [];
    const opt = {};
    for (let i = 0; i < argv.length; i += 1) {
        if (argv[i].startsWith('--')) {
            const key = argv[i].slice(2);
            const next = argv[i + 1];
            opt[key] = next && !next.startsWith('--') ? (i += 1, next) : true;
        } else pos.push(argv[i]);
    }
    return { pos, opt };
}
