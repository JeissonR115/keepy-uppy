#!/usr/bin/env python3
"""Focused tests for the loopback-only read-only dashboard sidecar."""

from __future__ import annotations

import http.server
import json
import socket
import sys
import threading
import time
import unittest
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))

from dashboard_server import (  # noqa: E402
    DashboardUDPReceiver,
    LatestSnapshotStore,
    MAX_DATAGRAM_BYTES,
    SCHEMA_VERSION,
    STALE_AFTER_SECONDS,
    make_request_handler,
)


def valid_snapshot(session_id: str = "test-session", sequence: int = 1) -> dict[str, object]:
    player = {
        "position": [1.0, 2.0],
        "velocity": [0.0, 0.0],
        "movement_state": "normal",
        "is_on_floor": True,
        "is_dashing": False,
        "dash_available": True,
    }
    return {
        "v": SCHEMA_VERSION,
        "sid": session_id,
        "seq": sequence,
        "at": 12345,
        "status": "active",
        "match": {
            "state": "active",
            "mode": "human_vs_ai",
            "arena": "primary-flat",
            "tick": 12,
            "turn": "player_2",
            "round": 1,
            "score": [0, 0],
            "sets": [0, 0],
            "bounds": [0.0, 0.0, 320.0, 180.0],
        },
        "players": {
            "p1": [
                player["position"],
                player["velocity"],
                player["movement_state"],
                player["is_on_floor"],
                player["is_dashing"],
                player["dash_available"],
            ],
            "p2": [
                player["position"],
                player["velocity"],
                player["movement_state"],
                player["is_on_floor"],
                player["is_dashing"],
                player["dash_available"],
            ],
        },
        "balloon": {
            "p": [160.0, 50.0],
            "v": [2.0, -3.0],
            "serve": False,
        },
        "policy": {
            "kind": "heuristic",
            "model": "not_applicable",
            "selected": {
                "intent": "wait",
                "score": 0.0,
                "reason": "hold",
                "command": [0.0, 0.0, False, False, False],
            },
            "next_available": False,
            "candidates": [],
            "latency_usec": None,
        },
        "prediction": {
            "kind": "estimate",
            "status": "uncertain",
            "samples": [],
        },
        "rival": {"available": False},
    }


class DashboardServerTests(unittest.TestCase):
    def test_valid_latest_snapshot_and_sequence_ordering(self) -> None:
        store = LatestSnapshotStore()
        first = json.dumps(valid_snapshot(sequence=4)).encode()
        self.assertTrue(store.accept_datagram(first))
        self.assertFalse(store.accept_datagram(first))
        self.assertFalse(
            store.accept_datagram(json.dumps(valid_snapshot(sequence=3)).encode())
        )
        self.assertTrue(
            store.accept_datagram(json.dumps(valid_snapshot(sequence=5)).encode())
        )
        self.assertTrue(
            store.accept_datagram(
                json.dumps(valid_snapshot(session_id="reconnected", sequence=0)).encode()
            )
        )
        self.assertEqual(store.latest()["snapshot"]["sid"], "reconnected")
        self.assertEqual(store.latest()["snapshot"]["seq"], 0)

    def test_rejects_malformed_oversized_and_incompatible_packets(self) -> None:
        store = LatestSnapshotStore()
        packets = [
            b"",
            b"{bad json",
            b'{"value":NaN}',
            b" " * (MAX_DATAGRAM_BYTES + 1),
            json.dumps(valid_snapshot()).replace(
                '"v": 1', '"v": 2'
            ).encode(),
        ]
        for packet in packets:
            with self.subTest(packet_length=len(packet)):
                self.assertFalse(store.accept_datagram(packet))
        invalid = valid_snapshot()
        invalid["players"] = []
        self.assertFalse(store.accept_datagram(json.dumps(invalid).encode()))
        self.assertEqual(store.latest()["state"], "disconnected")

    def test_reports_stale_snapshots_without_deleting_latest_value(self) -> None:
        store = LatestSnapshotStore()
        self.assertTrue(store.accept_datagram(json.dumps(valid_snapshot()).encode()))
        store._received_monotonic = time.monotonic() - STALE_AFTER_SECONDS - 1
        latest = store.latest()
        self.assertEqual(latest["state"], "stale")
        self.assertIsNotNone(latest["snapshot"])

    def test_udp_receiver_binds_loopback_and_accepts_local_snapshot(self) -> None:
        store = LatestSnapshotStore()
        receiver = DashboardUDPReceiver(store, 0)
        sender = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        try:
            self.assertEqual(receiver.socket.getsockname()[0], "127.0.0.1")
            receiver.start()
            sender.sendto(
                json.dumps(valid_snapshot()).encode(),
                ("127.0.0.1", receiver.port),
            )
            deadline = time.monotonic() + 1.0
            while time.monotonic() < deadline:
                if store.latest()["snapshot"] is not None:
                    break
                time.sleep(0.01)
            self.assertEqual(store.latest()["snapshot"]["seq"], 1)
        finally:
            sender.close()
            receiver.close()

    def test_http_dashboard_is_local_read_only_and_serves_assets(self) -> None:
        store = LatestSnapshotStore()
        server = http.server.ThreadingHTTPServer(
            ("127.0.0.1", 0),
            make_request_handler(store),
        )
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        base_url = f"http://127.0.0.1:{server.server_address[1]}"
        try:
            self.assertEqual(server.server_address[0], "127.0.0.1")
            with urllib.request.urlopen(base_url + "/") as response:
                self.assertEqual(response.status, 200)
                self.assertIn(b"Keepy Uppy AI Monitor", response.read())
                self.assertIn(
                    "frame-ancestors 'none'",
                    response.headers["Content-Security-Policy"],
                )
            with urllib.request.urlopen(base_url + "/dashboard.js") as response:
                self.assertEqual(response.status, 200)
                self.assertIn(b"/api/latest", response.read())
            with urllib.request.urlopen(base_url + "/api/latest") as response:
                self.assertEqual(json.load(response)["state"], "disconnected")
            request = urllib.request.Request(
                base_url + "/api/control",
                data=b'{"action":"dash"}',
                method="POST",
            )
            with self.assertRaises(urllib.error.HTTPError) as error:
                urllib.request.urlopen(request)
            self.assertEqual(error.exception.code, 405)
            with self.assertRaises(urllib.error.HTTPError) as error:
                urllib.request.urlopen(base_url + "/api/control")
            self.assertEqual(error.exception.code, 404)
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=1.0)


if __name__ == "__main__":
    unittest.main()
