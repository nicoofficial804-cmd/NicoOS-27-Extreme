#!/usr/bin/env python3
"""Boot a NicoOS ISO in QEMU and run a shell script as the live user.

The guest is controlled over a Unix serial socket.  The script is transferred
base64-encoded, so it never has to be embedded in a shell command line.  The
full serial transcript and an optional framebuffer screenshot are retained.

This intentionally uses only the Python standard library so it can run on the
build host without installing test dependencies.
"""

from __future__ import annotations

import argparse
import base64
import os
import re
import select
import shutil
import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path

PROJ = Path(__file__).resolve().parent.parent
DEFAULT_ISO = PROJ / "out" / "NicoOS-27-Extreme-x86_64.iso"


class Serial:
    def __init__(self, sock: socket.socket, log_path: Path):
        self.sock = sock
        self.log_path = log_path
        self.log_path.parent.mkdir(parents=True, exist_ok=True)
        self.log = self.log_path.open("wb")
        self.buffer = ""
        self.cursor = 0

    def close(self) -> None:
        self.log.close()
        self.sock.close()

    def send(self, text: str) -> None:
        self.sock.sendall(text.encode())

    def send_lines(self, text: str, delay: float = 0.012) -> None:
        """Send input slowly enough that the emulated UART cannot overrun."""
        for line in text.splitlines(True):
            self.send(line)
            time.sleep(delay)

    def _fill(self, timeout: float) -> None:
        readable, _, _ = select.select([self.sock], [], [], timeout)
        if not readable:
            return
        data = self.sock.recv(65536)
        if not data:
            raise EOFError("QEMU serial closed")
        self.log.write(data)
        self.log.flush()
        self.buffer += data.decode("utf-8", "replace")

    def read_until(self, needle: str, timeout: float) -> str:
        deadline = time.monotonic() + timeout
        while True:
            index = self.buffer.find(needle, self.cursor)
            if index >= 0:
                end = index + len(needle)
                chunk = self.buffer[self.cursor:end]
                self.cursor = end
                return chunk
            if time.monotonic() >= deadline:
                raise TimeoutError(f"timeout waiting for {needle!r}; tail={self.buffer[-800:]!r}")
            self._fill(1.0)

    def read_until_re(self, pattern: str, timeout: float) -> str:
        compiled = re.compile(pattern)
        deadline = time.monotonic() + timeout
        while True:
            match = compiled.search(self.buffer, self.cursor)
            if match:
                self.cursor = match.end()
                return match.group(0)
            if time.monotonic() >= deadline:
                raise TimeoutError(f"timeout waiting for /{pattern}/; tail={self.buffer[-800:]!r}")
            self._fill(1.0)


def connect_socket(path: Path, timeout: float) -> socket.socket:
    deadline = time.monotonic() + timeout
    last_error: Exception | None = None
    while time.monotonic() < deadline:
        try:
            sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            sock.connect(str(path))
            return sock
        except OSError as exc:
            last_error = exc
            time.sleep(0.1)
    raise RuntimeError(f"cannot connect to {path}: {last_error}")


def monitor_command(sock_path: Path, command: str, timeout: float = 10.0) -> str:
    if not sock_path.exists():
        return ""
    sock = connect_socket(sock_path, 5.0)
    try:
        sock.settimeout(timeout)
        sock.sendall((command + "\n").encode())
        output = b""
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            try:
                data = sock.recv(65536)
            except socket.timeout:
                break
            if not data:
                break
            output += data
            if b"(qemu)" in output:
                break
        return output.decode("utf-8", "replace")
    finally:
        sock.close()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--iso", type=Path, default=DEFAULT_ISO)
    parser.add_argument("--script", type=Path, required=True, help="shell script to run as nicoos")
    parser.add_argument("--log", type=Path, default=PROJ / ".build" / "test-results" / "live-runtime.log")
    parser.add_argument("--screenshot", type=Path, default=None)
    parser.add_argument("--timeout", type=float, default=420.0)
    parser.add_argument("--memory", default="4096")
    parser.add_argument("--cpus", default="4")
    parser.add_argument("--label", default="NICOOS_27")
    parser.add_argument(
        "--gpu",
        choices=("virtio", "bochs"),
        default="virtio",
        help="virtio-vga-gl with EGL headless (default) or emulated Bochs VGA",
    )
    parser.add_argument("--keep", action="store_true")
    args = parser.parse_args()

    if not args.iso.is_file():
        print(f"ISO non trovata: {args.iso}", file=sys.stderr)
        return 2
    if not args.script.is_file():
        print(f"script non trovato: {args.script}", file=sys.stderr)
        return 2
    for tool in ("qemu-system-x86_64", "xorriso"):
        if not shutil.which(tool):
            print(f"strumento mancante: {tool}", file=sys.stderr)
            return 2

    work = Path(tempfile.mkdtemp(prefix="nicoos-runtime."))
    boot = work / "boot"
    serial_sock = work / "serial.sock"
    monitor_sock = work / "monitor.sock"
    args.log.parent.mkdir(parents=True, exist_ok=True)
    transcript = args.log
    qemu: subprocess.Popen[bytes] | None = None
    serial: Serial | None = None
    try:
        subprocess.run(
            ["xorriso", "-osirrox", "on", "-indev", str(args.iso), "-extract", "/arch/boot/x86_64", str(boot)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        command = [
            "qemu-system-x86_64",
            "-accel", "kvm",
            "-machine", "q35",
            "-m", str(args.memory),
            "-smp", str(args.cpus),
            "-kernel", str(boot / "vmlinuz-linux"),
            "-initrd", str(boot / "initramfs-linux.img"),
            "-append",
            f"archisobasedir=arch archisolabel={args.label} console=ttyS0 quiet loglevel=3",
            "-cdrom", str(args.iso),
            "-serial", f"unix:{serial_sock},server=on,wait=off",
            "-monitor", f"unix:{monitor_sock},server=on,wait=off",
            "-nic", "user,model=virtio-net-pci",
            "-device", "virtio-rng-pci",
            "-no-reboot",
        ]
        if args.gpu == "virtio":
            command[command.index("-cdrom"):command.index("-cdrom")] = [
                "-vga", "none",
                "-device", "virtio-vga-gl",
                "-display", "egl-headless",
            ]
        else:
            command[command.index("-cdrom"):command.index("-cdrom")] = ["-display", "none"]
        qemu = subprocess.Popen(command, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
        serial = Serial(connect_socket(serial_sock, 20.0), transcript)
        print(f"QEMU avviato (pid {qemu.pid}); log: {transcript}", flush=True)
        serial.read_until("login:", 120.0)
        serial.send("nicoos\n")
        serial.read_until("Password:", 20.0)
        serial.send("nicoos\n")
        # Wait for zsh to replace the login process.  Sending commands before
        # that point can lose them when login flushes its input queue.
        serial.read_until("%", 20.0)
        time.sleep(0.5)
        # Leave zsh's interactive line editor.  A POSIX shell with a simple
        # prompt gives deterministic command handling: no zsh line rewriting
        # and no ambiguous readiness.  Wait for that prompt before feeding the
        # environment and test script.
        serial.send(
            "stty -echo\n"
            "PS1='__NICOOS_SH__ '; export PS1\n"
            "exec /bin/sh -i\n"
        )
        serial.read_until("__NICOOS_SH__ ", 20.0)
        serial.send(
            "export XDG_RUNTIME_DIR=/run/user/1000\n"
            "export XDG_SESSION_TYPE=wayland\n"
            "export XDG_CURRENT_DESKTOP=Hyprland\n"
            "export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus\n"
            "for s in /run/user/1000/wayland-*; do [ -S \"$s\" ] && export WAYLAND_DISPLAY=\"${s##*/}\" && break; done\n"
            "i=0; while [ \"$i\" -lt 90 ]; do\n"
            "  sig=; for d in /run/user/1000/hypr/*; do [ -S \"$d/.socket.sock\" ] && sig=${d##*/}; done\n"
            "  if [ -n \"$sig\" ]; then export HYPRLAND_INSTANCE_SIGNATURE=\"$sig\"; break; fi\n"
            "  sleep 1; i=$((i+1))\n"
            "done\n"
            "[ -S /tmp/.X11-unix/X0 ] && export DISPLAY=:0\n"
            "printf '__NICOOS_ENV_READY__\\n'\n"
        )
        serial.read_until_re(r"__NICOOS_ENV_READY__\r?\n", 30.0)
        encoded = base64.b64encode(args.script.read_bytes()).decode("ascii")
        serial.send("base64 -d >/tmp/nicoos-runtime-test.sh <<'__NICOOS_B64__'\n")
        time.sleep(0.2)
        for offset in range(0, len(encoded), 76):
            serial.send(encoded[offset:offset + 76] + "\n")
            time.sleep(0.02)
        serial.send("__NICOOS_B64__\nchmod +x /tmp/nicoos-runtime-test.sh\n")
        time.sleep(0.2)
        serial.send("/tmp/nicoos-runtime-test.sh; printf '\\n__NICOOS_SCRIPT_RC__:%s\\n' \"$?\"\n")
        marker = serial.read_until_re(r"__NICOOS_SCRIPT_RC__:([0-9]+)\r?\n", args.timeout)
        match = re.search(r"__NICOOS_SCRIPT_RC__:([0-9]+)", marker)
        rc = int(match.group(1)) if match else 1
        if args.screenshot:
            args.screenshot.parent.mkdir(parents=True, exist_ok=True)
            ppm = work / "screen.ppm"
            monitor_command(monitor_sock, f"screendump {ppm}")
            if ppm.is_file():
                if shutil.which("ffmpeg"):
                    subprocess.run(
                        ["ffmpeg", "-loglevel", "error", "-y", "-i", str(ppm), str(args.screenshot)],
                        check=False,
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                    )
                else:
                    shutil.copy2(ppm, args.screenshot.with_suffix(".ppm"))
        print(f"script rc={rc}; transcript: {transcript}", flush=True)
        return rc
    except Exception as exc:  # noqa: BLE001 - diagnostic harness
        print(f"ERRORE: {type(exc).__name__}: {exc}", file=sys.stderr)
        if qemu is not None and qemu.poll() is None:
            qemu.terminate()
            try:
                _, error = qemu.communicate(timeout=5)
            except subprocess.TimeoutExpired:
                qemu.kill()
                _, error = qemu.communicate()
            if error:
                print(error.decode("utf-8", "replace")[-2000:], file=sys.stderr)
        return 1
    finally:
        if serial is not None:
            serial.close()
        if qemu is not None and qemu.poll() is None:
            qemu.terminate()
            try:
                qemu.wait(timeout=10)
            except subprocess.TimeoutExpired:
                qemu.kill()
                qemu.wait()
        if not args.keep:
            # xorriso preserves read-only mode bits on extracted boot files.
            # Restore owner write permission on the whole tree before removal,
            # otherwise the read-only parent directory blocks unlink().
            for path in work.rglob("*"):
                try:
                    path.chmod(path.stat().st_mode | 0o200)
                except OSError:
                    pass
            shutil.rmtree(work, ignore_errors=True)
        else:
            print(f"cartella temporanea: {work}", flush=True)


if __name__ == "__main__":
    raise SystemExit(main())
