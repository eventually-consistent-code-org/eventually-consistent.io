#!/usr/bin/env node

//***************************************************************************
// Tests for the viewer-response function
// Script by John Reed
//***************************************************************************
//
// Run it: node infrastructure/terraform/functions/viewer-response.test.js
//
// The function is loaded the way OpenTofu loads it, with the headers read
// out of cdn.tf and variables.tf. A header that goes missing from there
// fails here.
//
// Exit: 0 every case held, 1 at least one did not, 2 nothing to test with.

'use strict';

// Imports
const fs = require('fs');
const path = require('path');
const vm = require('vm');

// Constants
const HERE = __dirname;
const CODE = path.join(HERE, '..');

// The list in cdn.tf, between its braces: "name" = "value" or a variable
const block = /viewer_response_headers = \{\n([\s\S]*?)\n {2}\}/.exec(fs.readFileSync(path.join(CODE, 'cdn.tf'), 'utf8'));
const policy = /variable "content_security_policy" \{[\s\S]*?default\s+= "([^"]+)"/
    .exec(fs.readFileSync(path.join(CODE, 'variables.tf'), 'utf8'));

if (!block || !policy) {
    console.error('no headers found in cdn.tf or variables.tf... nothing to test with.');
    process.exit(2);
}

const headers = {};
block[1].split('\n').forEach((line) => {
    const entry = /^\s*"([^"]+)"\s*=\s*(?:"([^"]*)"|var\.content_security_policy)$/.exec(line);
    if (!entry) {
        console.error(`could not read this line of cdn.tf: ${line}`);
        process.exit(2);
    }
    headers[entry[1]] = entry[2] === undefined ? policy[1] : entry[2];
});

const source = fs.readFileSync(path.join(HERE, 'viewer-response.js'), 'utf8')
    .replace('__HEADERS__', () => JSON.stringify(headers));
const sandbox = {};
vm.createContext(sandbox);
vm.runInContext(source + '\nthis.handler = handler;', sandbox);


// What the visitor gets when the site answered with these headers
function answer(status, sent, host) {
    return sandbox.handler({
        request: { headers: host ? { host: { value: host } } : {} },
        response: { statusCode: status, headers: sent || {} }
    });
}

// Is this host kept out of search engines?
const hidden = (host) => (answer(200, {}, host).headers['x-robots-tag'] || {}).value === 'noindex';

const page = answer(200, {
    'content-type': { value: 'text/html; charset=utf-8' },
    'cache-control': { value: 'public, max-age=0, s-maxage=300, must-revalidate' },
    'x-frame-options': { value: 'SAMEORIGIN' }
});
const value = (name) => (page.headers[name] || {}).value;

// Main
const cases = [
    ['nobody may frame the site', value('x-frame-options') === 'DENY'],
    ['the content security policy is sent, report only', value('content-security-policy-report-only') === policy[1]],
    ['it says who may frame the site too', policy[1].includes("frame-ancestors 'none'")],
    ['it is not enforced yet', value('content-security-policy') === undefined],
    ['camera, location, microphone and payment are off',
        value('permissions-policy') === 'camera=(), geolocation=(), microphone=(), payment=()'],
    ['the cache header is left alone', value('cache-control') === 'public, max-age=0, s-maxage=300, must-revalidate'],
    ['the content type is left alone', value('content-type') === 'text/html; charset=utf-8'],
    ['the status is left alone', page.statusCode === 200 && answer(304).statusCode === 304],
    ['an answer with no headers gets them too', Object.keys(answer(200).headers).length === Object.keys(headers).length],
    ['every name is lowercase, or CloudFront answers with an error',
        Object.keys(page.headers).every((name) => name === name.toLowerCase())],
    ['the staging address is kept out of search engines', hidden('d111111abcdef8.cloudfront.net')],
    ['however it is typed', hidden('D111111ABCDEF8.CloudFront.net')],
    ['the real site never is', !hidden('eventually-consistent.io') && !hidden('www.eventually-consistent.io')],
    ['nor a host that only looks like staging',
        !hidden('d1.cloudfront.net.example.com') && !hidden('cloudfront.net.eventually-consistent.io')],
    ['nor an answer to a request with no host', !hidden('')],
    ['no value can start a second header', Object.values(headers).every((text) => !/[\r\n]/.test(text))],
];
const failed = cases.filter(([, ok]) => !ok);

failed.forEach(([name]) => console.log(`FAIL   ${name}`));
console.log(`cases=${cases.length} failed=${failed.length}`);
console.log(failed.length ? 'the viewer-response function did not hold.' : 'the viewer-response function held.');
process.exit(failed.length ? 1 : 0);
