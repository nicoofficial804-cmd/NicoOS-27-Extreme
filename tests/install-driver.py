#!/usr/bin/env python3
"""Disposable QEMU driver for the NicoOS Calamares installation test.

This is test-only tooling: it attaches a qcow2 disk, boots the live ISO, and
exposes a tiny JSON command socket so the test can launch Calamares, take
screenshots and send keyboard events without touching a real disk.

Usage:
    python3 tests/install-driver.py start
    python3 tests/install-driver.py cmd '{"op":"screen","path":"..."}'
    python3 tests/install-driver.py stop
"""

from __future__ import annotations

import base64
import json
import os
import select
import shutil
import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path

PROJ = Path(__file__).resolve().parent.parent
ISO = PROJ / "out/NicoOS-27-Extreme-x86_64.iso"
STATE = PROJ / ".build/install-test"
SOCK = STATE / "driver.sock"
DISK = STATE / "disk.qcow2"


class Serial:
    def __init__(self, path: Path, log: Path):
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.connect(str(path))
        self.log = log.open("ab")
        self.buf = ""

    def send(self, text: str) -> None:
        self.sock.sendall(text.encode())
        time.sleep(0.05)

    def fill(self, timeout: float = 0.5) -> None:
        ready, _, _ = select.select([self.sock], [], [], timeout)
        if not ready:
            return
        data = self.sock.recv(65536)
        if not data:
            return
        self.log.write(data)
        self.log.flush()
        self.buf += data.decode("utf-8", "replace")

    def wait(self, needle: str, timeout: float = 90.0) -> bool:
        deadline = time.monotonic() + timeout
        while needle not in self.buf:
            if time.monotonic() > deadline:
                return False
            self.fill()
        return True

    def command(self, text: str, timeout: float = 30.0) -> str:
        marker = f"__CMD_DONE_{time.time_ns()}__"
        self.send(text + f"; printf '\\n{marker}:%s\\n' \"$?\"\n")
        deadline = time.monotonic() + timeout
        while marker not in self.buf:
            if time.monotonic() > deadline:
                return f"TIMEOUT waiting for {marker}"
            self.fill()
        return self.buf


def monitor(path: Path, command: str, timeout: float = 10.0) -> str:
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.connect(str(path))
    sock.settimeout(timeout)
    sock.sendall((command + "\n").encode())
    out = b""
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            data = sock.recv(65536)
        except socket.timeout:
            break
        if not data:
            break
        out += data
        if b"(qemu)" in out:
            break
    sock.close()
    return out.decode("utf-8", "replace")


class Driver:
    def __init__(self):
        STATE.mkdir(parents=True, exist_ok=True)
        self.boot = STATE / "boot"
        self.serial_path = STATE / "serial.sock"
        self.monitor_path = STATE / "monitor.sock"
        self.qemu: subprocess.Popen[bytes] | None = None
        self.serial: Serial | None = None

    def start(self) -> None:
        if SOCK.exists():
            SOCK.unlink()
        if self.serial_path.exists():
            self.serial_path.unlink()
        if self.monitor_path.exists():
            self.monitor_path.unlink()
        if not DISK.exists():
            subprocess.run(["qemu-img", "create", "-f", "qcow2", str(DISK), "20G"], check=True)
        if not (self.boot / "vmlinuz-linux").is_file():
            subprocess.run(
                ["xorriso", "-osirrox", "on", "-indev", str(ISO), "-extract", "/arch/boot/x86_64", str(self.boot)],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        cmd = [
            "qemu-system-x86_64",
            "-accel", "kvm",
            "-machine", "q35",
            "-m", "4096",
            "-smp", "4",
            "-kernel", str(self.boot / "vmlinuz-linux"),
            "-initrd", str(self.boot / "initramfs-linux.img"),
            "-append", "archisobasedir=arch archisolabel=NICOOS_27 console=ttyS0 quiet loglevel=3",
            "-cdrom", str(ISO),
            "-drive", f"file={DISK},if=virtio,format=qcow2,cache=unsafe",
            "-vga", "none",
            "-device", "virtio-vga-gl",
            "-display", "egl-headless",
            "-serial", f"unix:{self.serial_path},server=on,wait=off",
            "-monitor", f"unix:{self.monitor_path},server=on,wait=off",
            "-nic", "user,model=virtio-net-pci",
            "-device", "virtio-rng-pci",
            "-no-reboot",
        ]
        self.qemu = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
        deadline = time.monotonic() + 20
        while not self.serial_path.exists() and time.monotonic() < deadline:
            time.sleep(0.1)
        self.serial = Serial(self.serial_path, STATE / "serial.log")
        if not self.serial.wait("login:", 120):
            raise RuntimeError("guest did not reach the login prompt")
        self.serial.send("nicoos\n")
        self.serial.wait("Password:", 20)
        self.serial.send("nicoos\n")
        self.serial.wait("%", 20)
        self.serial.send("stty -echo\nPS1='__NICOOS_SH__ '; export PS1\nexec /bin/sh -i\n")
        self.serial.wait("__NICOOS_SH__ ", 20)
        self.serial.send(
            "export XDG_RUNTIME_DIR=/run/user/1000\n"
            "export XDG_SESSION_TYPE=wayland\n"
            "export XDG_CURRENT_DESKTOP=Hyprland\n"
            "export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus\n"
            "for s in /run/user/1000/wayland-*; do [ -S \"$s\" ] && export WAYLAND_DISPLAY=\"${s##*/}\" && break; done\n"
            "printf '__NICOOS_READY__\\n'\n"
        )
        self.serial.wait("__NICOOS_READY__", 30)
        print(f"ready: disk={DISK} qemu={self.qemu.pid}", flush=True)

    def serve(self) -> None:
        server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        server.bind(str(SOCK))
        server.listen(4)
        print(f"driver socket: {SOCK}", flush=True)
        while True:
            conn, _ = server.accept()
            data = b""
            while not data.endswith(b"\n"):
                chunk = conn.recv(4096)
                if not chunk:
                    break
                data += chunk
            try:
                req = json.loads(data.decode())
                resp = self.handle(req)
            except Exception as exc:  # noqa: BLE001
                resp = {"error": f"{type(exc).__name__}: {exc}"}
            conn.sendall((json.dumps(resp) + "\n").encode())
            conn.close()

    def handle(self, req: dict) -> dict:
        assert self.serial is not None
        op = req["op"]
        if op == "cmd":
            return {"output": self.serial.command(req["text"], req.get("timeout", 30))}
        if op == "screen":
            out = monitor(self.monitor_path, f"screendump {req['path']} -f png")
            return {"output": out.strip(), "path": req["path"]}
        if op == "key":
            out = monitor(self.monitor_path, f"sendkey {req['keys']}")
            return {"output": out.strip()}
        if op == "mouse":
            out = monitor(self.monitor_path, f"mouse_move {req.get('dx', 0)} {req.get('dy', 0)}")
            return {"output": out.strip()}
        if op == "mouse_button":
            out = monitor(self.monitor_path, f"mouse_button {req['state']}")
            return {"output": out.strip()}
        if op == "quit":
            if self.qemu is not None and self.qemu.poll() is None:
                self.qemu.terminate()
            return {"output": "quitting"}
        return {"error": f"unknown op {op}"}

    def stop(self) -> None:
        if self.qemu is not None and self.qemu.poll() is None:
            self.qemu.terminate()
            try:
                self.qemu.wait(timeout=10)
            except subprocess.TimeoutExpired:
                self.qemu.kill()
        if SOCK.exists():
            SOCK.unlink()


def client(req: dict) -> dict:
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.connect(str(SOCK))
    sock.sendall((json.dumps(req) + "\n").encode())
    data = b""
    while not data.endswith(b"\n"):
        chunk = sock.recv(65536)
        if not chunk:
            break
        data += chunk
    sock.close()
    return json.loads(data.decode())


def main() -> int:
    mode = sys.argv[1] if len(sys.argv) > 1 else "start"
    if mode == "start":
        drv = Driver()
        try:
            drv.start()
            drv.serve()
        except KeyboardInterrupt:
            drv.stop()
            return 0
        except Exception as exc:  # noqa: BLE001
            drv.stop()
            print(f"ERROR: {exc}", file=sys.stderr)
            return 1
    if mode == "stop":
        try:
            print(client({"op": "quit"}))
        except OSError:
            pass
        Path(SOCK).unlink(missing_ok=True)
        return 0
    if mode == "request":
        print(client(json.loads(sys.argv[2])))
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
