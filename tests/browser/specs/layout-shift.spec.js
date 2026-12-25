/*
 * A page keeps its shape while its pictures are still on the way.
 * Script by John Reed, 2026-12-25.
 */
const { test, expect } = require('@playwright/test');
const { ROUTES, WIDTHS, stayHome } = require('./support');

// In CSS pixels. A width in HTML is a whole number, so a scaled picture can
// be a fraction off. The Layout Instability draft counts a move from 3 up.
const LIMIT = 1;
// The home page and every product page in ROUTES lead with a picture
const LED_BY_A_PICTURE = ROUTES.filter((route) => route === '/' || /^\/products\/.+/.test(route));

for (const width of WIDTHS) {
    for (const route of LED_BY_A_PICTURE) {
        test(`${route} at ${width}px does not move when its picture arrives`, async ({ page }) => {
            await page.setViewportSize({ width, height: 900 });
            await stayHome(page);

            // Registered second, so pictures wait here until they are let go
            let letGo;
            const held = new Promise((resolve) => { letGo = resolve; });
            let waiting = 0;
            await page.route('**/img/**', async (request) => {
                waiting += 1;
                await held;
                await request.continue();
            });

            await page.goto(route, { waitUntil: 'commit' });
            const picture = page.locator('.ec-flagship__art img');
            await expect(picture).toHaveCount(1);
            await page.waitForFunction(() => document.readyState !== 'loading' && document.styleSheets.length > 0);
            const place = () => page.evaluate(() => ['.ec-flagship__art img', '.ec-flagship__text', '.ec-flagship']
                .map((name) => document.querySelector(name).getBoundingClientRect())
                .flatMap((box) => [box.top, box.width, box.height]));

            const before = await place();
            await expect.poll(() => waiting).toBeGreaterThan(0);
            expect(await picture.evaluate((image) => image.naturalWidth)).toBe(0);

            letGo();
            await expect.poll(() => picture.evaluate((image) => image.naturalWidth)).toBeGreaterThan(0);
            const after = await place();
            const moved = after.map((value, index) => Math.abs(value - before[index]));
            expect(Math.max(...moved), `before ${before}, after ${after}`).toBeLessThanOrEqual(LIMIT);
        });
    }
}
