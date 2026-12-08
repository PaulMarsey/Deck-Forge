// Screenshots of the Flutter web build for review, run by the web job in CI.
// The opening is frozen at points on its 0-1 timeline with ?intro=<t>; tabs use the
// sample collection (?demo=1) with the opening off.
import { mkdirSync, writeFileSync } from 'node:fs';
import { chromium } from 'playwright';

const base = process.env.BASE_URL ?? 'http://localhost:8080/';
const phone = { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true };
const desktop = { viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 };

const introFrames = [0.04, 0.2, 0.34, 0.5, 0.6, 0.66, 0.72, 0.84, 0.92, 1];
const shots = [
  ...introFrames.map((t) => [`intro-${String(Math.round(t * 100)).padStart(3, '0')}`, `?intro=${t}`, phone]),
  ['tab-collection', '?demo=1&intro=off#/collection', phone],
  ['tab-upload', '?demo=1&intro=off#/upload', phone],
  ['tab-finder', '?demo=1&intro=off#/finder', phone],
  ['desktop-collection', '?demo=1&intro=off#/collection', desktop],
  ['desktop-finder', '?demo=1&intro=off#/finder', desktop],
  ['desktop-intro-072', '?intro=0.72', desktop],
];

mkdirSync('shots/small', { recursive: true });
const log = [];
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
for (const [name, query, device] of shots) {
  const context = await browser.newContext(device);
  const page = await context.newPage();
  page.on('console', (m) => {
    if (m.type() === 'error' || m.type() === 'warning') log.push(`[${name}] ${m.type()}: ${m.text()}`);
  });
  page.on('pageerror', (e) => log.push(`[${name}] page error: ${e.message}`));
  await page.goto(base + query, { waitUntil: 'networkidle', timeout: 60000 });
  await page
    .waitForSelector('flutter-view, flt-glass-pane', { timeout: 30000 })
    .catch(() => log.push(`[${name}] the Flutter view never appeared`));
  await page.waitForTimeout(3500);
  await page.screenshot({ path: `shots/${name}.png` });
  // A small copy for the job log, at CSS-pixel size.
  await page.screenshot({ path: `shots/small/${name}.jpg`, type: 'jpeg', quality: 72, scale: 'css' });
  await context.close();
}
writeFileSync('shots/console.txt', log.length ? log.join('\n') : 'No console errors or warnings.\n');
await browser.close();
console.log(`Saved ${shots.length} screenshots.`);
