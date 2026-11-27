#!/usr/bin/env python3
"""Loopback-only, read-only browser dashboard for Keepy Uppy AI telemetry."""

from __future__ import annotations

import argparse
import http.server
import json
import math
import socket
import sys
import threading
import time
from pathlib import Path
from urllib.parse import urlsplit


MAX_DATAGRAM_BYTES = 1200
SCHEMA_VERSION = 1
STALE_AFTER_SECONDS = 2.0
DEFAULT_UDP_PORT = 8766
DEFAULT_HTTP_PORT = 8767
_DASHBOARD_HTML = Path(__file__).with_name("dashboard.html")


def _reject_json_constant(value: str) -> None:
    raise ValueError(f"unsupported JSON number: {value}")


def _is_number(value: object) -> bool:
    if not isinstance(value, (int, float)) or isinstance(value, bool):
        return False
    try:
        return math.isfinite(value)
    except OverflowError:
        return False


def _is_vector(value: object) -> bool:
    return (
        isinstance(value, list)
        and len(value) == 2
        and all(_is_number(component) for component in value)
    )


def validate_snapshot(snapshot: object) -> bool:
    if not isinstance(snapshot, dict):
        return False
    if type(snapshot.get("v")) is not int:
        return False
    if snapshot["v"] != SCHEMA_VERSION:
        return False
    if not isinstance(snapshot.get("sid"), str) or not (
        0 < len(snapshot["sid"]) <= 64
    ):
        return False
    if type(snapshot.get("seq")) is not int or snapshot["seq"] < 0:
        return False
    if type(snapshot.get("at")) is not int or snapshot["at"] < 0:
        return False
    if not isinstance(snapshot.get("status"), str) or snapshot["status"] not in {
        "active",
        "paused",
    }:
        return False

    match = snapshot.get("match")
    if not isinstance(match, dict):
        return False
    if not all(
        isinstance(match.get(field), str) and len(match[field]) <= 64
        for field in ("state", "mode", "arena", "turn")
    ):
        return False
    if type(match.get("tick")) is not int or match["tick"] < 0:
        return False
    if type(match.get("round")) is not int or match["round"] < 0:
        return False
    if not all(
        isinstance(match.get(field), list)
        and len(match[field]) == 2
        and all(type(score) is int and score >= 0 for score in match[field])
        for field in ("score", "sets")
    ):
        return False
    if not isinstance(match.get("bounds"), list) or len(match["bounds"]) != 4:
        return False
    if not all(_is_number(value) for value in match["bounds"]):
        return False

    players = snapshot.get("players")
    if not isinstance(players, dict):
        return False
    for player_id in ("p1", "p2"):
        player = players.get(player_id)
        if not isinstance(player, list) or len(player) != 6:
            return False
        if not _is_vector(player[0]) or not _is_vector(player[1]):
            return False
        if not isinstance(player[2], str):
            return False
        if not all(type(player[index]) is bool for index in (3, 4, 5)):
            return False

    balloon = snapshot.get("balloon")
    if not isinstance(balloon, dict):
        return False
    if not _is_vector(balloon.get("p")) or not _is_vector(balloon.get("v")):
        return False
    if type(balloon.get("serve")) is not bool:
        return False

    policy = snapshot.get("policy")
    if not isinstance(policy, dict):
        return False
    if policy.get("kind") != "heuristic":
        return False
    if policy.get("model") != "not_applicable":
        return False
    selected = policy.get("selected")
    if not isinstance(selected, dict) or not isinstance(selected.get("intent"), str):
        return False
    if not _is_number(selected.get("score")) or not isinstance(selected.get("reason"), str):
        return False
    if not isinstance(selected.get("command"), list) or len(selected["command"]) != 5:
        return False
    if not all(_is_number(selected["command"][index]) for index in (0, 1)) or not all(
        type(selected["command"][index]) is bool for index in (2, 3, 4)
    ):
        return False
    if not all(-1.0 <= selected["command"][index] <= 1.0 for index in (0, 1)):
        return False
    if type(policy.get("next_available")) is not bool:
        return False
    if not isinstance(policy.get("candidates"), list) or len(policy["candidates"]) > 6:
        return False
    if len(policy.get("candidates", [])) and not all(
        isinstance(candidate, list)
        and len(candidate) == 4
        and isinstance(candidate[0], str)
        and _is_number(candidate[1])
        and type(candidate[2]) is bool
        and isinstance(candidate[3], str)
        for candidate in policy["candidates"]
    ):
        return False
    latency = policy.get("latency_usec")
    if latency is not None and (type(latency) is not int or latency < 0):
        return False

    prediction = snapshot.get("prediction")
    if not isinstance(prediction, dict) or prediction.get("kind") != "estimate":
        return False
    samples = prediction.get("samples")
    if not isinstance(samples, list) or len(samples) > 4:
        return False
    if not all(
        isinstance(sample, list)
        and len(sample) == 2
        and _is_vector(sample[1])
        and (sample[0] is None or _is_number(sample[0]))
        for sample in samples
    ):
        return False
    rival_estimate = snapshot.get("rival")
    if not isinstance(rival_estimate, dict):
        return False
    if rival_estimate.get("available") is True and (
        type(rival_estimate.get("n")) is not int
        or rival_estimate["n"] < 0
        or not isinstance(rival_estimate.get("rates"), list)
        or len(rival_estimate["rates"]) != 9
        or not all(_is_number(rate) for rate in rival_estimate["rates"])
    ):
        return False
    if rival_estimate.get("available") not in (True, False):
        return False
    return True


class LatestSnapshotStore:
    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._snapshot: dict[str, object] | None = None
        self._received_monotonic: float | None = None
        self._received_unix_ms: int | None = None
        self._session_id: str | None = None
        self._sequence = -1

    def accept_datagram(self, packet: bytes) -> bool:
        if not packet or len(packet) > MAX_DATAGRAM_BYTES:
            return False
        try:
            snapshot = json.loads(
                packet.decode("utf-8"),
                parse_constant=_reject_json_constant,
            )
        except (UnicodeDecodeError, json.JSONDecodeError, ValueError):
            return False
        if not validate_snapshot(snapshot):
            return False

        with self._lock:
            if (
                snapshot["sid"] == self._session_id
                and snapshot["seq"] <= self._sequence
            ):
                return False
            self._snapshot = snapshot
            self._session_id = snapshot["sid"]
            self._sequence = snapshot["seq"]
            self._received_monotonic = time.monotonic()
            self._received_unix_ms = int(time.time() * 1000)
        return True

    def latest(self) -> dict[str, object]:
        with self._lock:
            if self._snapshot is None or self._received_monotonic is None:
                return {
                    "state": "disconnected",
                    "age_ms": None,
                    "received_at_unix_ms": None,
                    "snapshot": None,
                }
            age_seconds = max(0.0, time.monotonic() - self._received_monotonic)
            return {
                "state": (
                    "connected" if age_seconds <= STALE_AFTER_SECONDS else "stale"
                ),
                "age_ms": round(age_seconds * 1000),
                "received_at_unix_ms": self._received_unix_ms,
                "snapshot": self._snapshot,
            }


class DashboardUDPReceiver:
    def __init__(self, store: LatestSnapshotStore, port: int) -> None:
        self.store = store
        self.socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.socket.bind(("127.0.0.1", port))
        self.socket.settimeout(0.25)
        self.port = int(self.socket.getsockname()[1])
        self._stopping = threading.Event()
        self._thread = threading.Thread(
            target=self._receive,
            name="keepy-uppy-dashboard-udp",
            daemon=True,
        )
        self.error: OSError | None = None

    def start(self) -> None:
        self._thread.start()

    def close(self) -> None:
        self._stopping.set()
        self.socket.close()
        self._thread.join(timeout=1.0)

    def _receive(self) -> None:
        while not self._stopping.is_set():
            try:
                packet, address = self.socket.recvfrom(MAX_DATAGRAM_BYTES + 1)
            except socket.timeout:
                continue
            except OSError as error:
                if not self._stopping.is_set():
                    self.error = error
                return
            if address[0] == "127.0.0.1":
                self.store.accept_datagram(packet)


def make_request_handler(store: LatestSnapshotStore) -> type[http.server.BaseHTTPRequestHandler]:
    page = _DASHBOARD_HTML.read_bytes()

    class DashboardRequestHandler(http.server.BaseHTTPRequestHandler):
        server_version = "KeepyUppyDashboard/1"

        def do_GET(self) -> None:
            path = urlsplit(self.path).path
            if path == "/":
                self._send(200, page, "text/html; charset=utf-8")
            elif path == "/dashboard.js":
                self._send(
                    200,
                    Path(__file__).with_name("dashboard.js").read_bytes(),
                    "text/javascript; charset=utf-8",
                )
            elif path == "/api/latest":
                body = json.dumps(store.latest(), separators=(",", ":")).encode("utf-8")
                self._send(200, body, "application/json; charset=utf-8")
            else:
                self._send(404, b'{"error":"not found"}', "application/json")

        def do_POST(self) -> None:
            self._send(405, b'{"error":"read only"}', "application/json")

        do_PUT = do_POST
        do_PATCH = do_POST
        do_DELETE = do_POST

        def _send(self, status: int, body: bytes, content_type: str) -> None:
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header(
                "Content-Security-Policy",
                "default-src 'self'; connect-src 'self'; script-src 'self'; "
                "style-src 'self' 'unsafe-inline'; object-src 'none'; "
                "base-uri 'none'; frame-ancestors 'none'",
            )
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, format_string: str, *args: object) -> None:
            print(
                "dashboard http: " + format_string % args,
                file=sys.stderr,
            )

    return DashboardRequestHandler


def _port(value: str) -> int:
    try:
        port = int(value)
    except ValueError as error:
        raise argparse.ArgumentTypeError("port must be an integer") from error
    if not 1024 <= port <= 65535:
        raise argparse.ArgumentTypeError("port must be between 1024 and 65535")
    return port


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--http-port", type=_port, default=DEFAULT_HTTP_PORT)
    args = parser.parse_args()

    store = LatestSnapshotStore()
    try:
        receiver = DashboardUDPReceiver(store, DEFAULT_UDP_PORT)
    except OSError as error:
        print(f"Could not start the local AI dashboard: {error}", file=sys.stderr)
        return 1
    try:
        http_server = http.server.ThreadingHTTPServer(
            ("127.0.0.1", args.http_port),
            make_request_handler(store),
        )
    except OSError as error:
        receiver.close()
        print(f"Could not start the local AI dashboard: {error}", file=sys.stderr)
        return 1

    receiver.start()
    print(
        "Keepy Uppy AI dashboard: "
        f"http://127.0.0.1:{args.http_port}/ "
        f"(UDP telemetry 127.0.0.1:{receiver.port})"
    )
    try:
        http_server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopping the local AI dashboard.")
    finally:
        http_server.server_close()
        receiver.close()
    if receiver.error is not None:
        print(f"Dashboard telemetry receiver stopped: {receiver.error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
