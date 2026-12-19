/*
 * What a reader sees on publishing day. scripts/check-browser.sh plants
 * three posts before it builds: one published an hour ago, one draft and
 * one dated next month. Their marker words arrive in the environment.
 * Script by John Reed, 2026-12-19.
 */
const { test, expect } = require('@playwright/test');
const { stayHome } = require('./support');

const NEW = process.env.EC_NEW_MARK;
const HIDDEN = process.env.EC_HIDDEN_MARK;

test.beforeAll(() => {
    if (!NEW || !HIDDEN) {
        throw new Error('EC_NEW_MARK and EC_HIDDEN_MARK are not set... run scripts/check-browser.sh.');
    }
});

test('the new post leads the journal and is first on home', async ({ page }) => {
    await stayHome(page);
    await page.goto('/posts/');
    const lead = page.locator('[data-ec-post]').first();
    await expect(lead).toHaveAttribute('data-ec-post', '/posts/zz-browser-new/');
    await expect(lead).toContainText('Latest');
    await page.goto('/');
    await expect(page.locator('[data-ec-post]').first()).toHaveAttribute('data-ec-post', '/posts/zz-browser-new/');
});

test('the new post opens, and search finds it', async ({ page }) => {
    await stayHome(page);
    const response = await page.goto('/posts/zz-browser-new/');
    expect(response.status()).toBe(200);
    await expect(page.locator('h1')).toContainText(NEW);
    await page.goto('/search/');
    await page.getByLabel('Search products and articles').fill(NEW);
    await expect(page.locator('#searchResults a').first()).toHaveAttribute('href', /\/posts\/zz-browser-new\/$/);
});

for (const slug of ['zz-browser-draft', 'zz-browser-future']) {
    test(`${slug} has no page`, async ({ page }) => {
        await stayHome(page);
        const response = await page.goto(`/posts/${slug}/`);
        expect(response.status()).toBe(404);
    });
}

test('a draft and a future post are on no page a reader browses, and search can not find them', async ({ page }) => {
    await stayHome(page);
    for (const route of ['/', '/posts/', '/archives/', '/tags/']) {
        await page.goto(route);
        await expect(page.locator('body')).not.toContainText(HIDDEN);
    }
    await page.goto('/search/');
    await page.getByLabel('Search products and articles').fill(HIDDEN);
    await expect(page.locator('#searchStatus')).toHaveText(/^Nothing found for/);
});
