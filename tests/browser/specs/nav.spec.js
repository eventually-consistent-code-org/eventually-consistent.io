/*
 * The navigation works on a phone with scripts switched off.
 * Script by John Reed, 2026-12-19.
 */
const { test, expect } = require('@playwright/test');
const { stayHome } = require('./support');

test.use({ javaScriptEnabled: false, viewport: { width: 320, height: 700 } });

test('all three primary links show at 320px with scripts off', async ({ page }) => {
    await stayHome(page);
    await page.goto('/');
    const nav = page.getByRole('navigation', { name: 'Primary' });
    for (const name of ['Products', 'Journal', 'About']) {
        await expect(nav.getByRole('link', { name, exact: true })).toBeVisible();
    }
});

test('a primary link goes where it says and marks where you are', async ({ page }) => {
    await stayHome(page);
    await page.goto('/');
    const nav = page.getByRole('navigation', { name: 'Primary' });
    await nav.getByRole('link', { name: 'Journal', exact: true }).click();
    await expect(page).toHaveURL(/\/posts\/$/);
    await expect(nav.getByRole('link', { name: 'Journal', exact: true })).toHaveAttribute('aria-current', /.+/);
});

test('the journal, the archive and the tags list posts with scripts off', async ({ page }) => {
    await stayHome(page);
    await page.goto('/posts/');
    expect(await page.locator('[data-ec-post]').count()).toBeGreaterThan(0);
    await page.goto('/archives/');
    expect(await page.locator('main a[href*="/posts/"]').count()).toBeGreaterThan(0);
    await page.goto('/tags/');
    expect(await page.locator('main a[href*="/tags/"]').count()).toBeGreaterThan(0);
});

test('search says it needs scripts and points at the archive and the tags', async ({ page }) => {
    await stayHome(page);
    await page.goto('/search/');
    await expect(page.locator('#searchInput')).toBeDisabled();
    await expect(page.locator('.ec-search__else a')).toHaveCount(2);
});
