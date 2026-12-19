/*
 * What every browser test shares.
 * Script by John Reed, 2026-12-19.
 */

// Constants
// The pages a visitor can reach from the navigation and the footer, plus
// one of each kind underneath them.
const ROUTES = Object.freeze([
    '/',
    '/products/',
    '/products/egad/',
    '/products/optica/',
    '/products/scope/',
    '/products/majyx-ai/',
    '/products/ballot-foundry/',
    '/posts/',
    '/posts/wiring-gsd-and-beads/',
    '/about/',
    '/privacy/',
    '/search/',
    '/archives/',
    '/tags/'
]);
// A phone and a desktop
const WIDTHS = Object.freeze([390, 1440]);
// The one outside host a page may ask for: the visitor counter's script.
// The privacy page names it, and scripts/check-privacy.sh holds the page
// to that. Anything else asked for at run time fails the test.
const ALLOWED_OUTSIDE = Object.freeze(['gc.zgo.at']);

/**
 * Keep a page on this machine. Requests to anywhere else are stopped and
 * remembered, so a test never depends on the network and never counts as
 * a visit.
 *
 * @param page the Playwright page
 * @returns the list the outside hosts are collected in
 */
async function stayHome(page) {
    const outside = [];
    await page.route('**/*', (route) => {
        const host = new URL(route.request().url()).hostname;
        if (host === '127.0.0.1') {
            return route.continue();
        }
        outside.push(host);
        return route.abort();
    });
    return outside;
}

/**
 * Remember every uncaught script error on a page.
 *
 * @param page the Playwright page
 * @returns the list the errors are collected in
 */
function scriptErrors(page) {
    const errors = [];
    page.on('pageerror', (error) => errors.push(error.message));
    return errors;
}

module.exports = { ROUTES, WIDTHS, ALLOWED_OUTSIDE, stayHome, scriptErrors };
