#!/usr/bin/env python

"""
Purpose: Ask a running host for the whole site and compare it with a build:
every file byte for byte, its type, cache and security headers, every moved
address, the 404 page, http, www, and what must not be there. Works on staging
and on the live address once it is on CloudFront. Reads only.
Author(s): John Reed

Usage: check-host.py <build_dir> <base_url>
  SITE_BUCKET, ARTIFACT_BUCKET  bucket names, to ask S3 for a file with no
                                credentials. Left out, that case is printed
                                as not run and counted.
  EDGE                          a cloudfront.net name to connect to instead
                                of looking the host up. It asks that edge for
                                the real name, certificate included, before
                                DNS says so.

A cloudfront.net address has to say noindex on every file. Any other host
must not say it anywhere.

Exit: 0 all held, 1 something did not, 2 nothing could be compared.
"""

# Imports
import argparse
import collections
import concurrent.futures
import http.client
import json
import logging
import os
import pathlib
import re
import socket
import ssl
import sys
import types
import urllib.parse

# Constants
logging.basicConfig(format="%(asctime)s - %(levelname)s - %(name)s - %(message)s")
LOG = logging.getLogger("root.check_host")
LOG.setLevel(logging.INFO)

ROOT = pathlib.Path(__file__).resolve().parent.parent
REDIRECTS = ROOT / "infrastructure/terraform/functions/redirects.json"
WORKERS = 12
TIMEOUT = 30
EXIT_OK, EXIT_WRONG, EXIT_USAGE = 0, 1, 2

# From docs/deploy.md: what every file is sent with, and what a 404 is
FILE_HEADERS = types.MappingProxyType({
    "x-frame-options": "DENY",
    "permissions-policy": "camera=(), geolocation=(), microphone=(), payment=()",
    "x-content-type-options": "nosniff",
    "referrer-policy": "strict-origin-when-cross-origin",
    "strict-transport-security": "max-age=31536000",
})
# The outgoing edge function does not run on a 404, so AWS's policy speaks alone
MISSING_HEADERS = types.MappingProxyType({
    "x-frame-options": "SAMEORIGIN",
    "x-content-type-options": "nosniff",
    "referrer-policy": "strict-origin-when-cross-origin",
    "strict-transport-security": "max-age=31536000",
})
PAGE_CACHE = "public, max-age=0, s-maxage=300, must-revalidate"
ASSET_CACHE = "public, max-age=31536000, immutable"
KINDS = types.MappingProxyType({
    ".html": "text/html", ".css": "text/css", ".js": "text/javascript",
    ".json": "application/json", ".xml": "xml", ".txt": "text/plain",
    ".png": "image/png", ".jpg": "image/jpeg", ".webp": "image/webp",
    ".svg": "image/svg+xml", ".ico": "icon",
})

Answer = collections.namedtuple("Answer", "status headers body")


class Host:  # pylint: disable=too-few-public-methods
    """One host, asked over a fresh connection each time."""

    def __init__(self, base_url, edge=None):
        """
        :param base_url: https address of the site, with nothing after the host
        :param edge: a cloudfront.net name to connect to, DNS left out of it
        """
        parts = urllib.parse.urlsplit(base_url)
        if parts.scheme != "https" or not parts.hostname or parts.path not in ("", "/"):
            raise ValueError("the address has to be https://<host> and nothing more")
        if edge and not re.fullmatch(r"[a-z0-9]+\.cloudfront\.net", edge):
            raise ValueError("EDGE has to be a cloudfront.net name and nothing more")
        self.name = parts.hostname
        self.edge = edge
        self.staging = self.name.endswith(".cloudfront.net")

    def ask(self, path, method="GET", secure=True, headers=None):
        """Send one request and return the Answer. Never follows a redirect."""
        kind = http.client.HTTPSConnection if secure else http.client.HTTPConnection
        link = kind(self.name, timeout=TIMEOUT)
        try:
            if self.edge:
                # Another door, the same name asked for and the same proof wanted
                link.sock = socket.create_connection((self.edge, link.port), TIMEOUT)
                if secure:
                    link.sock = ssl.create_default_context().wrap_socket(
                        link.sock, server_hostname=self.name)
            link.request(method, path, headers=dict(headers or {}))
            got = link.getresponse()
            sent = {name.lower(): text for name, text in got.getheaders()}
            return Answer(got.status, sent, got.read())
        finally:
            link.close()


def differing(sent, wanted):
    """Name each header that is not what it should be."""
    return [f"{name} is {sent.get(name)!r}" for name, text in wanted.items()
            if sent.get(name) != text]


def robots(host, sent):
    """Staging says noindex, and the real site never does."""
    said = "noindex" in sent.get("x-robots-tag", "")
    if said == host.staging:
        return []
    return ["staging does not say noindex" if host.staging else "says noindex"]


def check_file(host, build, name):
    """One file: the same bytes, the right type, cache and headers."""
    path = "/" + urllib.parse.quote(name.removesuffix("index.html")
                                    if name.split("/")[-1] == "index.html" else name)
    got = host.ask(path)
    if got.status != 200:
        return [f"{path} answered {got.status}"]
    wrong = differing(got.headers, FILE_HEADERS) + robots(host, got.headers)
    if got.body != (build / name).read_bytes():
        wrong.append("is not the file in the build")
    if "default-src 'self'" not in got.headers.get("content-security-policy-report-only", ""):
        wrong.append("has no content security policy")
    kind = KINDS.get(pathlib.PurePath(name).suffix)
    if kind is None or kind not in got.headers.get("content-type", ""):
        wrong.append(f"content-type is {got.headers.get('content-type')!r}")
    cache = got.headers.get("cache-control")
    if name.endswith(".html") and cache != PAGE_CACHE:
        wrong.append(f"cache-control is {cache!r}")
    if name.startswith("assets/") and cache != ASSET_CACHE:
        wrong.append(f"cache-control is {cache!r}")
    return [f"{path} {text}" for text in wrong]


def check_moved(host, path, target):
    """A moved address: one 301, to the right place, and the place is there."""
    got = host.ask(path)
    if got.status != 301 or got.headers.get("location") != target:
        return [f"{path} answered {got.status} to {got.headers.get('location')!r}, not {target}"]
    landed = host.ask(target.split("#")[0]).status
    return [] if landed == 200 else [f"{path} lands on {target}, which answered {landed}"]


def check_missing(host, build, path):
    """An address with no page: a real 404, wearing the site's own page."""
    got = host.ask(path)
    if got.status != 404:
        return [f"{path} answered {got.status}, not 404"]
    wrong = differing(got.headers, MISSING_HEADERS)
    if got.body != (build / "404.html").read_bytes():
        wrong.append("is not the site's own 404 page")
    return [f"{path} {text}" for text in wrong]


def check_edges(host):
    """The front door: http, compression, a missing slash, and rude requests."""
    wrong = []
    got = host.ask("/about/", secure=False)
    if got.status != 301 or got.headers.get("location") != f"https://{host.name}/about/":
        wrong.append(f"http answered {got.status} to {got.headers.get('location')!r}")
    got = host.ask("/about")
    if got.status != 301 or got.headers.get("location") != "/about/":
        wrong.append(f"/about answered {got.status} to {got.headers.get('location')!r}")
    got = host.ask("/", headers={"Accept-Encoding": "gzip, br"})
    if got.headers.get("content-encoding") not in ("gzip", "br"):
        wrong.append("the home page is not compressed")
    for method in ("POST", "PUT", "DELETE"):
        if (status := host.ask("/", method=method).status) not in (403, 405):
            wrong.append(f"{method} answered {status}")
    # The hostile visitor: none of these may send anyone to another site
    for path in ("//example.com/", "//example.com", "/%2f%2fexample.com", "/\\example.com",
                 "/about?next=//example.com"):
        place = urllib.parse.urljoin(f"https://{host.name}/",
                                     host.ask(path).headers.get("location", "/"))
        if urllib.parse.urlsplit(place).hostname != host.name:
            wrong.append(f"{path} sends the visitor to {place}")
    return wrong


def check_www(host):
    """www goes to the apex in one hop, and takes the path and query along."""
    www = Host(f"https://www.{host.name}", host.edge)
    wrong = []
    for path in ("/", "/about/", "/search/?q=aws"):
        got = www.ask(path)
        if got.status != 301 or got.headers.get("location") != f"https://{host.name}{path}":
            wrong.append(f"www {path} answered {got.status} to {got.headers.get('location')!r}")
    return wrong


def check_bucket(bucket, path):
    """S3 itself, with no credentials: refused, for a file and for a list."""
    if not re.fullmatch(r"[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]", bucket):
        return ["a bucket name is not a bucket name"]
    s3 = Host(f"https://{bucket}.s3.us-east-1.amazonaws.com")
    return [f"S3 answered {status} to a stranger asking for {what}"
            for what, place in (("a file", path), ("the list", "/?list-type=2"))
            if (status := s3.ask(place).status) != 403]


def drafts():
    """Addresses of the pages in content/ that are marked draft."""
    found = []
    for page in sorted((ROOT / "content").rglob("*.md")):
        if re.search(r"^draft\s*[=:]\s*true\s*$", page.read_text(encoding="utf-8"), re.M):
            place = page.relative_to(ROOT / "content").with_suffix("")
            found.append("/" + (place.parent if place.name in ("index", "_index")
                                else place).as_posix() + "/")
    return found


def plan(host, build):
    """Every question to ask, as (group, function, arguments)."""
    moved = json.loads(REDIRECTS.read_text(encoding="utf-8"))
    names = sorted(item.relative_to(build).as_posix() for item in build.rglob("*")
                   if item.is_file() and item.name not in ("CNAME", ".DS_Store"))
    jobs = [("moved", check_moved, (host, *pair)) for pair in sorted(moved.items())]
    for name in names:
        path = "/" + name.removesuffix("index.html")
        if path in moved:
            continue
        if path.endswith("/page/1/"):
            jobs.append(("moved", check_moved, (host, path, path.removesuffix("page/1/"))))
            continue
        jobs.append(("files", check_file, (host, build, name)))
    jobs += [("missing", check_missing, (host, build, path))
             for path in ("/zz-not-a-page/", "/zz/not.html", *drafts())]
    jobs.append(("edges", check_edges, (host,)))
    if not host.staging:
        jobs.append(("www", check_www, (host,)))
    for name, path in (("SITE_BUCKET", "/index.html"),
                       ("ARTIFACT_BUCKET", "/releases/current.txt")):
        if os.environ.get(name):
            jobs.append(("buckets", check_bucket, (os.environ[name], path)))
    return jobs


def ask_all(jobs):
    """Run the questions side by side and collect what was wrong."""
    wrong = []
    with concurrent.futures.ThreadPoolExecutor(WORKERS) as pool:
        waiting = [(group, pool.submit(check, *extra)) for group, check, extra in jobs]
        for group, answer in waiting:
            try:
                wrong += [f"{group}: {text}" for text in answer.result()]
            except (OSError, http.client.HTTPException) as error:
                LOG.exception("a request in group %s got no answer", group)
                wrong.append(f"{group}: no answer, {error}")
    return wrong


def show(wrong):
    """Print each kind of finding once, so 200 alike never bury the odd one."""
    kinds = collections.defaultdict(list)
    for text in wrong:
        group, path, rest = (text.split(" ", 2) + ["", ""])[:3]
        kinds[(group, rest)].append(path)
    for (group, rest), paths in sorted(kinds.items(), key=lambda kind: len(kind[1])):
        more = f" (and {len(paths) - 1} more like it)" if len(paths) > 1 else ""
        print(f"WRONG  {group} {paths[0]} {rest}{more}")


def main():
    """Compare the host with the build and say how it went."""
    parser = argparse.ArgumentParser(description="Compare a running host with a build.")
    parser.add_argument("build_dir", type=pathlib.Path)
    parser.add_argument("base_url")
    args = parser.parse_args()

    try:
        host = Host(args.base_url, os.environ.get("EDGE"))
    except ValueError as error:
        LOG.error("%s... nothing was asked.", error)
        sys.exit(EXIT_USAGE)
    if not (args.build_dir / "index.html").is_file() or not (args.build_dir / "404.html").is_file():
        LOG.error("no home page or 404 page in the build... nothing was asked.")
        sys.exit(EXIT_USAGE)

    print(f"asking the {'staging' if host.staging else 'live'} host for the whole site"
          f"{', at the edge named in EDGE' if host.edge else ''}...")
    jobs = plan(host, args.build_dir)
    counts = collections.Counter(group for group, _, _ in jobs)
    if not counts["files"] or not counts["moved"]:
        LOG.error("no files or no moved addresses to ask for... nothing was compared.")
        sys.exit(EXIT_USAGE)
    wrong = ask_all(jobs)

    show(wrong)
    if not counts["buckets"]:
        print("not run: S3 with no credentials (SITE_BUCKET is not set)")
    print(" ".join(f"{group}={number}" for group, number in sorted(counts.items()))
          + f" drafts={len(drafts())} wrong={len(wrong)}")
    print("the host did not hold." if wrong else "the host held.")
    sys.exit(EXIT_WRONG if wrong else EXIT_OK)


if __name__ == "__main__":
    main()
