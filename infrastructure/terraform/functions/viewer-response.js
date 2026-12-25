//***************************************************************************
// Viewer response: the headers AWS's own policy does not send
// Script by John Reed
//***************************************************************************
//
// The Free plan takes AWS's ready-made response headers policy and refuses
// one of our own, so what that policy lacks is added here: the content
// security policy, the permissions policy, and no framing at all (the
// policy allows framing by the site itself).
//
// It also keeps the staging address out of search engines. Only an address
// under cloudfront.net is told noindex. Anything else, a host this can not
// read included, is left alone: staging in a search result is a nuisance,
// the real site missing from one is not.
//
// CloudFront does not run this when the origin answers 400 or higher. The
// 404 page goes out with the ready-made policy's headers only.
//
// The placeholder below is filled in by OpenTofu (see cdn.tf) and by the
// tests (viewer-response.test.js). Keep the syntax plain: this runs in
// CloudFront's JavaScript runtime, not in Node.

// Constants
var HEADERS = __HEADERS__;


// Main
function handler(event) {
    var response = event.response;
    var asked = event.request && event.request.headers && event.request.headers.host;
    var host = asked ? asked.value.toLowerCase() : '';

    // Header names have to be lowercase here, or CloudFront turns the
    // whole response into an error
    Object.keys(HEADERS).forEach(function (name) {
        response.headers[name] = { value: HEADERS[name] };
    });

    if (/^[a-z0-9-]+\.cloudfront\.net$/.test(host)) {
        response.headers['x-robots-tag'] = { value: 'noindex' };
    }

    return response;
}
