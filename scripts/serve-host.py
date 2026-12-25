#!/usr/bin/env python

"""
Purpose: Put a running host behind an address on this machine, so the browser
tests can use it. The site's own absolute links are pointed back here, or a
click would leave staging for the live site without anybody noticing.
Author(s): John Reed

Usage: serve-host.py <https://host> <port>
Listens on 127.0.0.1 only and passes on GET and HEAD, nothing else.
"""

# Imports
import http.client
import http.server
import logging
import sys
import urllib.parse

# Constants
logging.basicConfig(format="%(asctime)s - %(levelname)s - %(name)s - %(message)s")
LOG = logging.getLogger("root.serve_host")
LOG.setLevel(logging.INFO)

SITE = b"https://eventually-consistent.io"
# Only these carry links. Styles and scripts go through untouched, so their
# integrity hashes still mean something.
WITH_LINKS = ("text/html", "application/json", "application/xml", "application/rss+xml")
# Belong to one connection, or are worked out again below
LEFT_OUT = ("connection", "content-length", "transfer-encoding", "keep-alive", "date", "server")


class Relay(http.server.BaseHTTPRequestHandler):
    """Asks the host for whatever is asked here."""

    protocol_version = "HTTP/1.1"
    host = ""

    def do_GET(self):  # pylint: disable=invalid-name
        """Fetch it from the host and hand it on, links pointed back here."""
        here = f"http://127.0.0.1:{self.server.server_port}"
        link = http.client.HTTPSConnection(self.host, timeout=30)
        try:
            link.request(self.command, self.path)
            got = link.getresponse()
            body = got.read()
        except (OSError, http.client.HTTPException):
            LOG.exception("no answer from the host for %s", self.path)
            self.send_error(502, "no answer from the host")
            return
        finally:
            link.close()
        if got.headers.get_content_type() in WITH_LINKS:
            body = body.replace(SITE, here.encode())
        self.send_response(got.status)
        for name, text in got.getheaders():
            if name.lower() == "location":
                text = text.replace(SITE.decode(), here).replace(f"https://{self.host}", here)
            if name.lower() not in LEFT_OUT:
                self.send_header(name, text)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    do_HEAD = do_GET

    def log_message(self, format, *args):  # pylint: disable=redefined-builtin
        """Say nothing per request; the browser tests ask for hundreds."""


def main():
    """Check the address and serve until stopped."""
    if len(sys.argv) != 3 or not sys.argv[2].isdigit():
        LOG.error("usage: serve-host.py <https://host> <port>")
        sys.exit(2)
    parts = urllib.parse.urlsplit(sys.argv[1])
    if parts.scheme != "https" or not parts.hostname or parts.path not in ("", "/"):
        LOG.error("the address has to be https://<host> and nothing more.")
        sys.exit(2)
    Relay.host = parts.hostname
    with http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[2])), Relay) as server:
        LOG.info("passing requests on to the host...")
        server.serve_forever()


if __name__ == "__main__":
    main()
