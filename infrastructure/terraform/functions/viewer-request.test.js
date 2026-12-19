#!/usr/bin/env node

//***************************************************************************
// Table tests for the viewer-request function
// Script by John Reed
//***************************************************************************
//
// Run it: node infrastructure/terraform/functions/viewer-request.test.js
//
// The function is loaded the way OpenTofu loads it: the two placeholders
// filled in, nothing else changed. Expected answers come from the redirect
// manifest and from how the site has always answered, never from reading
// the function. Half the table is the hostile visitor.
//
// Exit: 0 every case held, 1 at least one did not, 2 nothing to test with.

'use strict';

// Imports
const fs = require('fs');
const path = require('path');
const vm = require('vm');

// Constants
const HERE = __dirname;
const APEX = 'eventually-consistent.io';
const STAGING = 'd111111abcdef8.cloudfront.net';

const redirects = JSON.parse(fs.readFileSync(path.join(HERE, 'redirects.json'), 'utf8'));
const moved = Object.keys(redirects);

if (moved.length === 0) {
    console.error('no redirects in redirects.json... nothing to test with.');
    process.exit(2);
}

const source = fs.readFileSync(path.join(HERE, 'viewer-request.js'), 'utf8')
    .replace('__CANONICAL_HOST__', APEX)
    .replace('__REDIRECTS__', JSON.stringify(redirects));
const sandbox = {};
vm.createContext(sandbox);
vm.runInContext(source + '\nthis.handler = handler;', sandbox);


// Ask the function about one request
function ask(uri, host, querystring) {
    const headers = host === null ? {} : { host: { value: host || APEX } };
    return sandbox.handler({ request: { method: 'GET', uri: uri, headers: headers, querystring: querystring || {} } });
}

const goesTo = (location) => (answer) => answer.statusCode === 301 && answer.headers.location.value === location;
const reads = (key) => (answer) => answer.statusCode === undefined && answer.uri === key;

// The table: what was asked, and what has to come back
const cases = [
    // How the site has always answered
    ['the home page is read from its index', ask('/'), reads('/index.html')],
    ['a page is read from its index', ask('/about/'), reads('/about/index.html')],
    ['a page without its slash is sent to the slash', ask('/about'), goesTo('/about/')],
    ['the query string rides along on a redirect', ask('/search', APEX, { q: { value: 'tofu' } }), goesTo('/search/?q=tofu')],
    ['a file is left alone', ask('/img/me.jpg'), reads('/img/me.jpg')],
    ['a feed is left alone', ask('/index.xml'), reads('/index.xml')],
    ['page one of a list goes back to the list', ask('/tags/aws/page/1/'), goesTo('/tags/aws/')],
    ['page one of the home list goes home', ask('/page/1/'), goesTo('/')],
    ['page two is a real page', ask('/posts/page/2/'), reads('/posts/page/2/index.html')],

    // The hosts
    ['www goes to the apex', ask('/about/', 'www.' + APEX), goesTo('https://' + APEX + '/about/')],
    ['www is matched whatever its case', ask('/', 'WWW.' + APEX.toUpperCase()), goesTo('https://' + APEX + '/')],
    ['a staging host is served, not bounced to production', ask('/about/', STAGING), reads('/about/index.html')],
    ['a request with no host header is served', ask('/about/', null), reads('/about/index.html')],

    // The hostile visitor: nothing here may become a redirect off this site
    ['a doubled slash is passed through untouched', ask('//evil.example/'), reads('//evil.example/')],
    ['a doubled slash without a slash at the end too', ask('//evil.example'), reads('//evil.example')],
    ['a backslash is passed through untouched', ask('/\\evil.example'), reads('/\\evil.example')],
    ['a climb is passed through untouched', ask('/a/../../etc/passwd'), reads('/a/../../etc/passwd')],
    ['a line break in the path is passed through untouched', ask('/x\r\nSet-Cookie: a=b'), reads('/x\r\nSet-Cookie: a=b')],
    ['a line break in the query is dropped', ask('/about', APEX, { x: { value: 'a\r\nSet-Cookie: b=c' } }), goesTo('/about/')],
    ['markup in the query is dropped', ask('/about', APEX, { x: { value: '"><script>' } }), goesTo('/about/')],
    ['a name every object has is not a redirect', ask('/constructor/'), reads('/constructor/index.html')],
    ['nor is this one', ask('/__proto__/'), reads('/__proto__/index.html')],
    ['a doubled slash on www is not echoed back', ask('//evil.example/', 'www.' + APEX), reads('//evil.example/')],
];

// Every moved address in the manifest: one hop, with and without the slash, and from www
moved.forEach((from) => {
    const to = redirects[from];
    cases.push([`${from} goes to ${to}`, ask(from), goesTo(to)]);
    cases.push([`${from} without its slash goes there in one hop`, ask(from.replace(/\/$/, '')), goesTo(to)]);
    cases.push([`${from} on www goes there in one hop`, ask(from, 'www.' + APEX), goesTo('https://' + APEX + to)]);
});

// Main
let failed = 0;
const allowed = new RegExp('^(/(?![/\\\\])|https://' + APEX.replace(/\./g, '\\.') + '/(?![/\\\\]))');

cases.forEach(([name, answer, holds]) => {
    let ok = holds(answer);

    // Whatever the case asked for: a redirect only ever stays on this site
    if (answer.statusCode === 301 && !allowed.test(answer.headers.location.value)) {
        ok = false;
    }

    if (!ok) {
        failed += 1;
        console.log(`FAIL   ${name}: ${JSON.stringify(answer)}`);
    }
});

console.log(`cases=${cases.length} failed=${failed}`);
console.log(failed ? 'the viewer-request function did not hold.' : 'the viewer-request function held.');
process.exit(failed ? 1 : 0);
