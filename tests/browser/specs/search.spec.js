/*
 * Search always says where it stands.
 * Script by John Reed, 2026-12-19.
 */
const { test, expect } = require('@playwright/test');
const { stayHome } = require('./support');

const status = (page) => page.locator('#searchStatus');
const rows = (page) => page.locator('#searchResults li');

test('it is ready, with a label and a count of what it can search', async ({ page }) => {
    await stayHome(page);
    await page.goto('/search/');
    await expect(status(page)).toHaveText(/^Ready\. \d+ pages to search\.$/);
    await expect(page.getByLabel('Search products and articles')).toBeEnabled();
    await expect(status(page)).toHaveAttribute('role', 'status');
});

test('a word that is on the site finds it, and says how many', async ({ page }) => {
    await stayHome(page);
    await page.goto('/search/');
    await page.getByLabel('Search products and articles').fill('terraform');
    await expect(status(page)).toHaveText(/^\d+ results? for "terraform"\.$/);
    expect(await rows(page).count()).toBeGreaterThan(0);
});

test('a word that is nowhere says so', async ({ page }) => {
    await stayHome(page);
    await page.goto('/search/');
    await page.getByLabel('Search products and articles').fill('zzqqxxnotaword');
    await expect(status(page)).toHaveText(/^Nothing found for "zzqqxxnotaword"\./);
    await expect(rows(page)).toHaveCount(0);
});

test('markup typed into the box comes back as text', async ({ page }) => {
    await stayHome(page);
    await page.goto('/search/');
    await page.getByLabel('Search products and articles').fill('<img src=x onerror=alert(1)>');
    await expect(status(page)).toHaveText(/^Nothing found for/);
    await expect(page.locator('#searchbox img')).toHaveCount(0);
});

test('the keyboard walks the results and Escape clears the box', async ({ page }) => {
    await stayHome(page);
    await page.goto('/search/');
    const box = page.getByLabel('Search products and articles');
    await box.fill('terraform');
    await expect(rows(page).first()).toBeVisible();
    await box.press('ArrowDown');
    await expect(rows(page).first().locator('a')).toBeFocused();
    await page.keyboard.press('ArrowUp');
    await expect(box).toBeFocused();
    await page.keyboard.press('Escape');
    await expect(box).toHaveValue('');
    await expect(status(page)).toHaveText(/^Ready\./);
});

for (const [name, answer] of [
    ['will not load', (route) => route.abort()],
    ['answers 404', (route) => route.fulfill({ status: 404, body: 'gone' })],
    ['comes back empty', (route) => route.fulfill({ status: 200, contentType: 'application/json', body: '[]' })]
]) {
    test(`when the index ${name}, search says it is not available`, async ({ page }) => {
        await stayHome(page);
        // Registered second, so this one answers first for the index
        await page.route('**/index.json', answer);
        await page.goto('/search/');
        await expect(status(page)).toHaveText(/^Search is not available right now\./);
        await expect(page.locator('#searchInput')).toBeDisabled();
    });
}
