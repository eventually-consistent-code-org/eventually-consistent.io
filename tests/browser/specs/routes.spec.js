/*
 * Every route loads, holds its shape and stays on this site.
 * Script by John Reed, 2026-12-19.
 */
const { test, expect } = require('@playwright/test');
const { ROUTES, WIDTHS, ALLOWED_OUTSIDE, stayHome, scriptErrors } = require('./support');

for (const width of WIDTHS) {
    for (const route of ROUTES) {
        test(`${route} at ${width}px loads and holds its shape`, async ({ page }) => {
            await page.setViewportSize({ width, height: 900 });
            const outside = await stayHome(page);
            const errors = scriptErrors(page);

            const response = await page.goto(route, { waitUntil: 'networkidle' });
            expect(response.status()).toBe(200);

            // One of each landmark, and exactly one top heading
            await expect(page.locator('h1')).toHaveCount(1);
            await expect(page.locator('main')).toHaveCount(1);
            await expect(page.getByRole('navigation', { name: 'Primary' })).toBeVisible();

            // The page never scrolls sideways
            const overflow = await page.evaluate(
                () => document.documentElement.scrollWidth - document.documentElement.clientWidth
            );
            expect(overflow).toBeLessThanOrEqual(0);

            // No image is a broken image
            const broken = await page.locator('img').evaluateAll(
                (images) => images.filter((image) => image.complete && image.naturalWidth === 0)
                    .map((image) => image.getAttribute('src'))
            );
            expect(broken).toEqual([]);

            expect(errors).toEqual([]);
            expect([...new Set(outside)].filter((host) => !ALLOWED_OUTSIDE.includes(host))).toEqual([]);
        });
    }
}

test('an address that is not a page answers 404', async ({ page }) => {
    await stayHome(page);
    const response = await page.goto('/zz-not-a-page/');
    expect(response.status()).toBe(404);
});

test('the old journal address lands on the journal', async ({ page }) => {
    await stayHome(page);
    await page.goto('/journal/');
    await page.waitForURL('**/posts/');
    await expect(page.locator('h1')).toHaveText('Journal');
});
