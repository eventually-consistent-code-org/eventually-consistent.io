//***************************************************************************
// Viewer request: redirects, then directory indexes
// Script by John Reed
//***************************************************************************
//
// Runs at the edge on every request, before the cache is looked at. It does
// four things, in this order:
//
//   1. www goes to the apex, straight to the final address (one hop).
//   2. A moved address answers 301. The list is generated from
//      docs/redirect-manifest.md by scripts/generate-redirects.py.
//   3. /something becomes /something/ (301), the way the site has always
//      answered.
//   4. /something/ is read from /something/index.html. No redirect.
//
// A redirect is only ever to a path on this site. An address with anything
// odd in it (a backslash, a doubled slash, a control character) is passed
// through untouched and the origin answers 404.
//
// The two placeholders below are filled in by OpenTofu (see cdn.tf) and by
// the tests (viewer-request.test.js). Keep the syntax plain: this runs in
// CloudFront's JavaScript runtime, not in Node.

// Constants
var CANONICAL_HOST = '__CANONICAL_HOST__';
var REDIRECTS = __REDIRECTS__;

// Every character a path on this site is allowed to have
var SAFE_PATH = /^\/[A-Za-z0-9._~%!$&'()*+,;=:@\/-]*$/;
var SAFE_QUERY = /^[A-Za-z0-9._~%!$'()*+,;=:@\/?&-]*$/;
var FIRST_PAGE = /^(.*)\/page\/1\/$/;


// Put the query string back together the way it arrived
function queryOf(request) {
    var parts = [];
    var names = Object.keys(request.querystring || {});

    names.forEach(function (name) {
        var entry = request.querystring[name];
        var values = entry.multiValue ? entry.multiValue : [entry];

        values.forEach(function (item) {
            parts.push(item.value === '' ? name : name + '=' + item.value);
        });
    });

    var query = parts.join('&');

    // Anything odd in the query string is dropped, never echoed
    return query && SAFE_QUERY.test(query) ? '?' + query : '';
}


// A path is safe to redirect to when it can only mean "this site"
function isSafe(uri) {
    return SAFE_PATH.test(uri) && uri.indexOf('//') === -1 && uri.indexOf('/../') === -1;
}


// Work out where a path lives now. Returns the path itself when it has not moved
function settle(uri) {
    var path = uri;
    var last = path.substring(path.lastIndexOf('/') + 1);

    // No trailing slash and no file extension: it is a page
    if (last !== '' && last.indexOf('.') === -1) {
        path = path + '/';
    }

    if (Object.prototype.hasOwnProperty.call(REDIRECTS, path)) {
        return REDIRECTS[path];
    }

    // Hugo writes /page/1/ as a pointer back to the first page of a list
    var first = FIRST_PAGE.exec(path);
    if (first) {
        return first[1] + '/';
    }

    return path;
}


function redirect(location) {
    return {
        statusCode: 301,
        statusDescription: 'Moved Permanently',
        headers: {
            'location': { value: location },
            'cache-control': { value: 'public, max-age=3600' }
        }
    };
}


// Main
function handler(event) {
    var request = event.request;
    var uri = request.uri;
    var host = request.headers.host ? request.headers.host.value.toLowerCase() : '';

    if (!isSafe(uri)) {
        return request;
    }

    var settled = settle(uri);

    if (host === 'www.' + CANONICAL_HOST) {
        return redirect('https://' + CANONICAL_HOST + settled + queryOf(request));
    }

    if (settled !== uri) {
        return redirect(settled + queryOf(request));
    }

    if (uri.charAt(uri.length - 1) === '/') {
        request.uri = uri + 'index.html';
    }

    return request;
}
