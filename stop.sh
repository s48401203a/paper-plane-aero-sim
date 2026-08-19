#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
stopped=0

kill_pidfile() {
	local file="$1"
	local label="$2"
	[[ -f "$file" ]] || return 0
	local pid
	pid="$(cat "$file" || true)"
	if [[ -n "${pid}" ]] && kill -0 "$pid" 2>/dev/null; then
		kill "$pid" 2>/dev/null || true
		sleep 0.3
		if kill -0 "$pid" 2>/dev/null; then
			kill -9 "$pid" 2>/dev/null || true
		fi
		echo "已停止 $label pid=$pid"
		stopped=1
	fi
	rm -f "$file"
}

if [[ -x "$HOME/.agents/skills/vite-preview-auto/scripts/stop-dev.sh" ]]; then
	if bash "$HOME/.agents/skills/vite-preview-auto/scripts/stop-dev.sh" "$ROOT"; then
		stopped=1
	else
		echo "stop-dev.sh 退出码 $? ，改用 pid 文件收尾" >&2
	fi
fi
kill_pidfile "$ROOT/.vite-dev.pid" "Vite"
kill_pidfile "$ROOT/.run/web.pid" "旧 HTML 服务"
kill_pidfile "$ROOT/.run/godot.pid" "Godot"
rm -f "$ROOT/.run/web.port"

while IFS= read -r extra; do
	[[ -z "$extra" ]] && continue
	kill "$extra" 2>/dev/null || true
	echo "已停止残留 pid=$extra"
	stopped=1
done < <(pgrep -f "tools/serve_web.py --root $ROOT/export/web" || true)

if [[ "$stopped" -eq 0 ]]; then
	echo "没有由本项目启动的服务"
fi
