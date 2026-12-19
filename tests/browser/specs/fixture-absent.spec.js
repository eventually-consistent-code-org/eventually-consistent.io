/*
 * The fixture never ships: the site a visitor gets has no such page.
 * Script by John Reed, 2026-12-19.
 */
const { test, expect } = require('@playwright/test');
const { stayHome } = require('./support');

test('the fixture page is not in the production site', async ({ page }) => {
    await stayHome(page);
    const response = await page.goto('/fixture/');
    expect(response.status()).toBe(404);
});
