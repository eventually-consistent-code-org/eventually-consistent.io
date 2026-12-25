/*
 * Browser tests for the site.
 * Script by John Reed, 2026-12-19.
 *
 * These never start a server themselves. scripts/check-browser.sh builds
 * two copies of the site, serves them on this machine and passes the two
 * addresses in. Run that script, not this config.
 */
const { defineConfig, devices } = require('@playwright/test');

// Constants
// chromium is what every pull request runs. The rest are asked for by name
// (BROWSERS, see check-browser.sh). WebKit is Safari's engine, not Safari.
const BROWSERS = Object.freeze({
    chromium: devices['Desktop Chrome'],
    firefox: devices['Desktop Firefox'],
    webkit: devices['Desktop Safari'],
    iphone: devices['iPhone 15'],
    android: devices['Pixel 7']
});

// Variables
const names = (process.env.EC_BROWSERS || 'chromium').split(' ').filter(Boolean);
const site = process.env.EC_SITE_URL;
const fixture = process.env.EC_FIXTURE_URL;

if (!site || !fixture) {
    throw new Error('EC_SITE_URL and EC_FIXTURE_URL are not set... run scripts/check-browser.sh.');
}

const unknown = names.filter((name) => !Object.hasOwn(BROWSERS, name));
if (unknown.length || !names.length) {
    throw new Error(`no browser called ${unknown.join(', ') || '(nothing)'}... pick from ${Object.keys(BROWSERS).join(' ')}.`);
}

module.exports = defineConfig({
    testDir: './specs',
    fullyParallel: true,
    // A stray test.only would quietly skip everything else
    forbidOnly: true,
    // A test that passes on the second try is a test that failed
    retries: 0,
    reporter: [['list']],
    timeout: 30000,
    use: {
        baseURL: site,
        trace: 'off'
    },
    projects: names.map((name) => ({ name, use: { ...BROWSERS[name] } }))
});
