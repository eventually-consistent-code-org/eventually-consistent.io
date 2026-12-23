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

    // Header names have to be lowercase here, or CloudFront turns the
    // whole response into an error
    Object.keys(HEADERS).forEach(function (name) {
        response.headers[name] = { value: HEADERS[name] };
    });

    return response;
}
