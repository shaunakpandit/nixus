"""mitmproxy addon: record every request an audited app makes, answer it, forward nothing."""

import json

from mitmproxy import http

BODY_LIMIT = 4096


def record(**event):
    with open("/results/requests.jsonl", "a") as log:
        log.write(json.dumps(event) + "\n")


def running():
    record(sink="ready")


def request(flow):
    record(
        client=flow.client_conn.peername[0],
        method=flow.request.method,
        url=flow.request.pretty_url,
        headers=dict(flow.request.headers),
        body=flow.request.get_content(strict=False)[:BODY_LIMIT].decode(errors="replace"),
    )
    flow.response = http.Response.make(200, b"{}", {"content-type": "application/json"})


def tls_failed_client(data):
    record(client=data.context.client.peername[0], tls_refused=data.context.client.sni, error=data.conn.error)
