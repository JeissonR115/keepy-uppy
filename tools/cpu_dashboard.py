#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from examples.cpu_bridge_client import CPUBridgeClient, CPUBridgeError


class Dashboard:
    def __init__(
        self, godot: str, godot_port: int, level: str, seed: int
    ) -> None:
        self.level = level
        self.seed = seed
        self.paused = False
        self.complete = False
        self.events: list[dict[str, Any]] = []
        self.process = subprocess.Popen(
            [
                godot,
                "--headless",
                "--path",
                str(ROOT),
                "res://src/scenes/simulation/cpu_simulation.tscn",
                "--",
                f"--port={godot_port}",
                f"--level={level}",
                "--speed=1",
                f"--seed={seed}",
                "--mode=cpu-vs-local",
            ],
            cwd=ROOT,
        )
        try:
            self.client = self._connect(godot_port)
            geometry_result = self._command("get_level_geometry", {"level": level})
            self.geometry = geometry_result["result"]
            reset_result = self._command("reset", {"seed": seed, "level": level})
            self.observation = reset_result["result"]["observation"]
        except (OSError, CPUBridgeError, RuntimeError, KeyError):
            if hasattr(self, "client"):
                self.client.close()
            if self.process.poll() is None:
                self.process.terminate()
                self.process.wait()
            raise

    def _connect(self, port: int) -> CPUBridgeClient:
        deadline = time.monotonic() + 15.0
        last_error: OSError | CPUBridgeError | None = None
        while time.monotonic() < deadline:
            if self.process.poll() is not None:
                raise RuntimeError(
                    f"Godot simulation exited with status {self.process.returncode}."
                )
            try:
                return CPUBridgeClient(port=port, timeout=1.0)
            except (OSError, CPUBridgeError) as error:
                last_error = error
                time.sleep(0.1)
        raise RuntimeError(f"Could not connect to the Godot bridge: {last_error}")

    def _command(self, command: str, payload: dict[str, Any]) -> dict[str, Any]:
        sequence = self.client.send_command(command, payload)
        while True:
            message = self.client.receive()
            if message.get("type") == "episode_event":
                continue
            if (
                message.get("type") == "command_result"
                and message.get("sequence") == sequence
            ):
                return message
            raise CPUBridgeError("Bridge returned an unexpected message during a command.")

    def state(self) -> dict[str, Any]:
        if not self.paused and not self.complete:
            result = self._command("step", {"n": 3})["result"]
            self.observation = result["observation"]
            self.complete = bool(result.get("complete", False))
            self.events.extend(result.get("events", []))
            self.events = self.events[-20:]
        return {
            "geometry": self.geometry,
            "observation": self.observation,
            "events": self.events,
            "paused": self.paused,
        }

    def control(self, action: str) -> dict[str, Any]:
        if action == "pause":
            self.paused = not self.paused
        elif action == "reset":
            result = self._command(
                "reset", {"seed": self.seed, "level": self.level}
            )["result"]
            self.observation = result["observation"]
            self.events.clear()
            self.complete = False
            self.paused = False
        else:
            raise ValueError(f"Unknown control action: {action}")
        return self.state()

    def close(self) -> None:
        try:
            self.client.close_session()
            self.client.receive()
        except (OSError, CPUBridgeError):
            pass
        self.client.close()
        if self.process.poll() is None:
            self.process.terminate()
            try:
                self.process.wait(timeout=3)
            except subprocess.TimeoutExpired:
                self.process.kill()
                self.process.wait()


def create_handler(dashboard: Dashboard) -> type[BaseHTTPRequestHandler]:
    class Handler(BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            if self.path == "/":
                content = (ROOT / "tools" / "cpu_dashboard.html").read_bytes()
                self._send(200, content, "text/html; charset=utf-8")
            elif self.path == "/api/state":
                try:
                    self._send_json(200, dashboard.state())
                except (OSError, CPUBridgeError, KeyError) as error:
                    self._send_json(500, {"error": str(error)})
            else:
                self._send_json(404, {"error": "Not found."})

        def do_POST(self) -> None:
            if self.path != "/api/control":
                self._send_json(404, {"error": "Not found."})
                return
            try:
                length = int(self.headers.get("Content-Length", "0"))
                if length < 1 or length > 1024:
                    raise ValueError("Request body must be between 1 and 1024 bytes.")
                payload = json.loads(self.rfile.read(length))
                if not isinstance(payload, dict) or not isinstance(payload.get("action"), str):
                    raise ValueError("Control request requires an action string.")
                self._send_json(200, dashboard.control(payload["action"]))
            except ValueError as error:
                self._send_json(400, {"error": str(error)})
            except (OSError, CPUBridgeError, KeyError) as error:
                self._send_json(500, {"error": str(error)})

        def _send_json(self, status: int, payload: dict[str, Any]) -> None:
            self._send(
                status,
                json.dumps(payload, allow_nan=False).encode("utf-8"),
                "application/json; charset=utf-8",
            )

        def _send(self, status: int, content: bytes, content_type: str) -> None:
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(content)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(content)

        def log_message(self, format: str, *args: Any) -> None:
            print(f"[dashboard] {format % args}")

    return Handler


def main() -> None:
    parser = argparse.ArgumentParser(description="Local browser dashboard for the CPU simulation.")
    default_godot = os.environ.get("GODOT_EXECUTABLE", "godot")
    parser.add_argument(
        "--godot",
        default=default_godot,
        help=f"Godot executable (default: {default_godot})",
    )
    parser.add_argument("--port", type=int, default=8766, help="Dashboard port (default: 8766)")
    parser.add_argument("--bridge-port", type=int, default=8765)
    parser.add_argument("--level", default="classic")
    parser.add_argument("--seed", type=int, default=1)
    args = parser.parse_args()
    godot = shutil.which(args.godot)
    if godot is None:
        raise SystemExit(f"Godot executable not found: {args.godot}")
    dashboard = Dashboard(godot, args.bridge_port, args.level, args.seed)
    try:
        server = HTTPServer(("127.0.0.1", args.port), create_handler(dashboard))
        print(f"CPU dashboard: http://127.0.0.1:{args.port}")
        try:
            server.serve_forever()
        finally:
            server.server_close()
    finally:
        dashboard.close()


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\nStopping CPU dashboard.")
