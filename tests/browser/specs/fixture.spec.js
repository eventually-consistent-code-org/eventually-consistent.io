/*
 * The awkward cases, on the fixture page. The fixture is a draft, so it
 * lives only in the second site check-browser.sh builds (with drafts on).
 * Script by John Reed, 2026-12-19.
 */
const { test, expect } = require('@playwright/test');
const { stayHome } = require('./support');

test.use({ baseURL: process.env.EC_FIXTURE_URL });

test('artwork that is not on disk falls back to an initial, never a broken image', async ({ page }) => {
    await stayHome(page);
    const response = await page.goto('/fixture/', { waitUntil: 'networkidle' });
    expect(response.status()).toBe(200);

    const card = page.locator('.ec-card', { hasText: 'Test case: missing artwork' });
    await expect(card).toHaveCount(1);
    await expect(card.locator('img')).toHaveCount(0);
    await expect(card.locator('.ec-card__monogram')).toHaveText('T');

    const broken = await page.locator('img').evaluateAll(
        (images) => images.filter((image) => image.complete && image.naturalWidth === 0)
            .map((image) => image.getAttribute('src'))
    );
    expect(broken).toEqual([]);
});

test('a very long product name wraps and the page still does not scroll sideways', async ({ page }) => {
    await page.setViewportSize({ width: 320, height: 700 });
    await stayHome(page);
    await page.goto('/fixture/');
    const overflow = await page.evaluate(
        () => document.documentElement.scrollWidth - document.documentElement.clientWidth
    );
    expect(overflow).toBeLessThanOrEqual(0);
});
