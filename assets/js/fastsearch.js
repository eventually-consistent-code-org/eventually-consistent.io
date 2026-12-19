/*
 * Search for the site, run in the browser.
 * Script by John Reed, 2026-12-19.
 *
 * This file sits at the same path as the theme's fastsearch.js, so the
 * theme's own <head> picks it up and bundles it with Fuse. The theme is
 * not edited. What this one adds: a status line that always says where
 * things stand (loading, ready, how many found, nothing found, index
 * will not load), and results whose title is the link.
 *
 * Nothing typed here is sent anywhere. The index is one JSON file from
 * this site, fetched once, and matching happens on this page.
 */
import * as params from '@params';

// Variables
const box = document.getElementById('searchbox');
const input = document.getElementById('searchInput');
const list = document.getElementById('searchResults');
const status = document.getElementById('searchStatus');

let fuse = null;
let total = 0;

const defaults = {
    distance: 100,
    threshold: 0.4,
    ignoreLocation: true,
    keys: ['title', 'permalink', 'summary', 'content']
};

// Site-wide tuning from hugo.toml [params.fuseOpts], when there is any
const options = () => {
    const o = params.fuseOpts;
    if (!o) {
        return defaults;
    }
    return {
        isCaseSensitive: o.iscasesensitive ?? false,
        includeScore: o.includescore ?? false,
        includeMatches: o.includematches ?? false,
        minMatchCharLength: o.minmatchcharlength ?? 1,
        shouldSort: o.shouldsort ?? true,
        findAllMatches: o.findallmatches ?? false,
        keys: o.keys ?? defaults.keys,
        location: o.location ?? 0,
        threshold: o.threshold ?? defaults.threshold,
        distance: o.distance ?? defaults.distance,
        ignoreLocation: o.ignorelocation ?? defaults.ignoreLocation
    };
};

// One place writes the status line, so every state is said the same way
const say = (text, state) => {
    status.textContent = text;
    box.dataset.state = state;
};

// What a result is, from where it lives
const kindOf = (permalink) => {
    let path = permalink;
    try {
        path = new URL(permalink, window.location.href).pathname;
    } catch (error) {
        // keep the raw value; the label below falls back to Page
    }
    if (path.startsWith('/posts/')) {
        return 'Article';
    }
    if (path.startsWith('/products/')) {
        return 'Product';
    }
    return 'Page';
};

const clear = () => {
    list.replaceChildren();
};

// Results are built from text nodes only; nothing from the index is
// ever parsed as HTML.
const show = (results) => {
    const rows = document.createDocumentFragment();
    for (const result of results) {
        const row = document.createElement('li');
        const link = document.createElement('a');
        link.className = 'ec-search__link';
        link.href = result.item.permalink;
        link.textContent = result.item.title;
        const kind = document.createElement('span');
        kind.className = 'ec-search__kind';
        kind.textContent = kindOf(result.item.permalink);
        row.append(link, kind);
        rows.append(row);
    }
    list.replaceChildren(rows);
};

const search = () => {
    if (!fuse) {
        return;
    }
    const query = input.value.trim();
    if (!query) {
        clear();
        say(`Ready. ${total} pages to search.`, 'ready');
        return;
    }
    const limit = params.fuseOpts?.limit;
    const results = limit ? fuse.search(query, { limit }) : fuse.search(query);
    if (results.length === 0) {
        clear();
        say(`Nothing found for "${query}". Try a shorter word, or browse the archive or the tags below.`, 'none');
        return;
    }
    show(results);
    say(`${results.length} ${results.length === 1 ? 'result' : 'results'} for "${query}".`, 'results');
};

const debounce = (fn, wait) => {
    let timer;
    return (...args) => {
        clearTimeout(timer);
        timer = window.setTimeout(() => fn(...args), wait);
    };
};

// Main
const start = async () => {
    if (!box || !input || !list || !status) {
        return;
    }
    say('Loading the search index...', 'loading');
    try {
        const response = await fetch(box.dataset.index);
        if (!response.ok) {
            throw new Error(`search index returned ${response.status}`);
        }
        const pages = await response.json();
        // An index with nothing in it is a broken index, not a quiet site
        if (!Array.isArray(pages) || pages.length === 0) {
            throw new Error('search index is empty');
        }
        total = pages.length;
        fuse = new Fuse(pages, options());
    } catch (error) {
        console.error(`search unavailable: ${error.message}`);
        say('Search is not available right now. The archive and the tags below still work.', 'unavailable');
        return;
    }
    input.disabled = false;
    say(`Ready. ${total} pages to search.`, 'ready');
};

window.addEventListener('load', start);
input?.addEventListener('input', debounce(search, 150));

// Arrow keys walk the results; Escape clears the box
document.addEventListener('keydown', (event) => {
    if (!box?.contains(document.activeElement)) {
        return;
    }
    const links = [...list.querySelectorAll('a')];
    const at = links.indexOf(document.activeElement);
    if (event.key === 'Escape') {
        input.value = '';
        search();
        input.focus();
    } else if (event.key === 'ArrowDown' && links.length) {
        event.preventDefault();
        links[Math.min(at + 1, links.length - 1)].focus();
    } else if (event.key === 'ArrowUp' && links.length) {
        event.preventDefault();
        if (at <= 0) {
            input.focus();
        } else {
            links[at - 1].focus();
        }
    }
});
