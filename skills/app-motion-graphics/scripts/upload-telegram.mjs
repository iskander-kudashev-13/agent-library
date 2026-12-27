// Отправляет ролик в чат через бота и печатает file_id — им потом шлёт рассылка,
// не загружая файл заново. Сначала шли себе/владельцу: так ролик видно ровно как пользователю.
//
//   node --env-file=.env upload-telegram.mjs <chat_id> clip.mp4 ["<b>подпись</b>"] [--button "Текст|https://…"]
//
// Нужен TELEGRAM_BOT_TOKEN в окружении.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { basename } from 'node:path';
import { parseArgs } from './browser.mjs';

const { pos, opt } = parseArgs(process.argv.slice(2));
const [chatId, file, caption] = pos;
const token = process.env.TELEGRAM_BOT_TOKEN;
if (!token || !chatId || !file) {
    console.error('usage: TELEGRAM_BOT_TOKEN=… node upload-telegram.mjs <chat_id> <clip.mp4> [caption] [--button "Text|url"]');
    process.exit(1);
}

// Размер и длительность — из самого файла: без них Telegram сам угадывает пропорции.
const probe = execFileSync('ffprobe', [
    '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height:format=duration',
    '-of', 'json', file,
]).toString();
const meta = JSON.parse(probe);

const form = new FormData();
form.set('chat_id', chatId);
form.set('animation', new Blob([readFileSync(file)], { type: 'video/mp4' }), basename(file));
form.set('width', String(meta.streams[0].width));
form.set('height', String(meta.streams[0].height));
form.set('duration', String(Math.round(Number(meta.format.duration))));
if (caption) {
    form.set('caption', caption);
    form.set('parse_mode', 'HTML');
}
if (opt.button) {
    const [text, url] = String(opt.button).split('|');
    form.set('reply_markup', JSON.stringify({ inline_keyboard: [[{ text, url }]] }));
}

const res = await fetch(`https://api.telegram.org/bot${token}/sendAnimation`, { method: 'POST', body: form });
const body = await res.json();
if (!body.ok) {
    console.error(body.description);
    process.exit(1);
}
console.log((body.result.animation ?? body.result.document).file_id);
