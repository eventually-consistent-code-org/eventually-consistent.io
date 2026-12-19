/*
 * Browser tests for the site.
 * Script by John Reed, 2026-12-19.
 *
 * These never start a server themselves. scripts/check-browser.sh builds
 * two copies of the site, serves them on this machine and passes the two
 * addresses in. Run that script, not this config.
 */
const { defineConfig, devices } = require('@playwright/test');

// Variables
const site = process.env.EC_SITE_URL;
const fixture = process.env.EC_FIXTURE_URL;

if (!site || !fixture) {
    throw new Error('EC_SITE_URL and EC_FIXTURE_URL are not set... run scripts/check-browser.sh.');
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
    projects: [
        {
            name: 'chromium',
            use: { ...devices['Desktop Chrome'] }
        }
    ]
});
