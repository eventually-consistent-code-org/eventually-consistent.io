/*
 * An automated accessibility scan of every route, phone and desktop.
 * A clean scan is a floor, not a result: it finds a minority of problems.
 * Script by John Reed, 2026-12-19.
 */
const { test, expect } = require('@playwright/test');
const AxeBuilder = require('@axe-core/playwright').default;
const { ROUTES, WIDTHS, stayHome } = require('./support');

// WCAG 2.0, 2.1 and 2.2, levels A and AA
const TAGS = ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'wcag22aa'];

for (const width of WIDTHS) {
    for (const route of ROUTES) {
        test(`${route} at ${width}px has no finding from the scan`, async ({ page }) => {
            await page.setViewportSize({ width, height: 900 });
            await stayHome(page);
            await page.goto(route, { waitUntil: 'networkidle' });
            const results = await new AxeBuilder({ page }).withTags(TAGS).analyze();
            // Name the rule and how many places, so a failure reads at a glance
            expect(results.violations.map((found) => `${found.id}: ${found.nodes.length}`)).toEqual([]);
        });
    }
}
