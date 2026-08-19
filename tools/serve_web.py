#!/usr/bin/env python3
"""本地托管 Godot Web 导出。默认端口 8088，被占用则 +10。"""
from __future__ import annotations

import argparse
import functools
import http.server
import os
import socket
import sys
import webbrowser


def pick_port(start: int) -> int:
    port = start
    for _ in range(20):
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            try:
                s.bind(("127.0.0.1", port))
                return port
            except OSError:
                port += 10
    raise SystemExit(f"找不到可用端口，从 {start} 起试了 20 次")


class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".pck": "application/octet-stream",
        ".js": "application/javascript",
        ".json": "application/json",
    }

    def end_headers(self) -> None:
        self.send_header("Cache-Control", "no-cache, no-store, must-revalidate")
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()

    def log_message(self, fmt: str, *args) -> None:
        sys.stderr.write("%s - %s\n" % (self.address_string(), fmt % args))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", required=True)
    parser.add_argument("--port", type=int, default=int(os.environ.get("PORT", "8088")))
    parser.add_argument("--no-open", action="store_true")
    args = parser.parse_args()
    root = os.path.abspath(args.root)
    if not os.path.isfile(os.path.join(root, "index.html")):
        raise SystemExit(f"未找到 {root}/index.html ，请先导出 Web")
    os.chdir(root)
    port = pick_port(args.port)
    handler = functools.partial(Handler, directory=root)
    try:
        httpd = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler)
    except OSError as exc:
        raise SystemExit(f"无法监听 127.0.0.1:{port}: {exc}") from exc
    url = f"http://127.0.0.1:{port}/"
    port_file = os.environ.get("PORT_FILE", "")
    if port_file:
        try:
            with open(port_file, "w", encoding="utf-8") as f:
                f.write(str(port))
        except OSError as exc:
            httpd.server_close()
            raise SystemExit(f"无法写入端口文件 {port_file}: {exc}") from exc
    print(url, flush=True)
    if not args.no_open:
        if not webbrowser.open(url):
            print(f"打不开浏览器，请手动访问 {url}", file=sys.stderr, flush=True)
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        httpd.server_close()


if __name__ == "__main__":
    main()
