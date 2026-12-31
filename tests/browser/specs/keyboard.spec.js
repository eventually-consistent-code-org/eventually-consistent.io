/*
 * The whole page by keyboard: Tab reaches everything, in order, and you
 * can always see where you are.
 * Script by John Reed, 2026-12-25.
 */
const { test, expect } = require('@playwright/test');
const { ROUTES, stayHome } = require('./support');

// Safari leaves links out of Tab unless the reader turns that on, so the
// walk means nothing in its engine
test.skip(({ browserName }) => browserName === 'webkit', 'Tab skips links in WebKit by default');

// Waits until the page holds still: no scrolling, nothing fading in. The link
// back to the top fades in after a scroll, and a Tab pressed inside that
// moment walks past it. No hand is that fast; this test was (2026-12-31)
const settle = (page) => page.evaluate(async () => {
    const frame = () => new Promise((done) => { requestAnimationFrame(done); });
    const fading = () => document.getAnimations().some((item) => item.playState === 'running'
        && ['opacity', 'visibility'].includes(item.transitionProperty));
    let still = 0;
    let last = scrollY;
    while (still < 2) {
        await frame();
        still = scrollY !== last || fading() ? 0 : still + 1;
        last = scrollY;
    }
});

for (const route of ROUTES) {
    test(`${route} can be walked by keyboard, and shows where you are`, async ({ page }) => {
        await stayHome(page);
        await page.goto(route, { waitUntil: 'networkidle' });

        // Number everything a reader could use, in the order the page reads
        const most = await page.evaluate(() => {
            const usable = [...document.querySelectorAll('a[href], button, input, select, textarea, summary, [tabindex]')]
                .filter((item) => !item.disabled && item.checkVisibility()
                    && item.getAttribute('tabindex') !== '-1');
            usable.forEach((item, index) => { item.dataset.zzStop = index; });
            return usable.length;
        });
        expect(most).toBeGreaterThan(5);

        const reached = [];
        const unseen = [];
        for (let step = 0; step < most; step += 1) {
            await settle(page);
            await page.keyboard.press('Tab');
            const stop = await page.evaluate(() => {
                const item = document.activeElement;
                if (item === document.body) {
                    return null;
                }
                // A card's link draws its ring around the whole card, on ::after
                const ringed = [getComputedStyle(item), getComputedStyle(item, '::after')]
                    .some((style) => style.outlineStyle !== 'none' && parseFloat(style.outlineWidth) > 0);
                const box = item.getBoundingClientRect();
                return {
                    index: Number(item.dataset.zzStop ?? -1),
                    name: (item.textContent || item.getAttribute('aria-label') || item.id || item.tagName).trim().slice(0, 40),
                    ring: ringed,
                    shown: box.width > 1 && box.height > 1 && box.bottom > 0 && box.top < innerHeight
                };
            });
            // Past the last stop, focus goes back to the page itself
            if (!stop) {
                break;
            }
            reached.push(stop.index);
            if (!stop.ring || !stop.shown) {
                unseen.push(`${stop.name}: ring ${stop.ring}, on screen ${stop.shown}`);
            }
        }
        expect(unseen).toEqual([]);
        // Every one that shows, once, in order. Asked at the end, because
        // the link back to the top only shows once the page has scrolled.
        const showing = await page.evaluate(() => [...document.querySelectorAll('[data-zz-stop]')]
            .filter((item) => item.checkVisibility({ visibilityProperty: true }))
            .map((item) => Number(item.dataset.zzStop)));
        expect(reached).toEqual(showing);
    });
}

test('the first Tab is the way past the header, and it works', async ({ page }) => {
    await stayHome(page);
    await page.goto('/');
    await page.keyboard.press('Tab');
    await expect(page.locator(':focus')).toHaveAttribute('href', '#content');
    await page.keyboard.press('Enter');
    await expect(page).toHaveURL(/#content$/);
    await page.keyboard.press('Tab');
    expect(await page.evaluate(() => Boolean(document.activeElement.closest('main')))).toBe(true);
});
