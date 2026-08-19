#!/usr/bin/env bash
# 纸飞机：气动模拟
#   ./start.sh           Vite 预览 HTML（已在跑则不新开标签）
#   ./start.sh --export  重导出 Godot Web，然后让 Vite 热更新当前页
#   ./start.sh --native  桌面 Godot
#   ./start.sh --editor  编辑器
#   ./start.sh --test    无头自测
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
PID_DIR="$ROOT/.run"
GODOT_PID_FILE="$PID_DIR/godot.pid"
EXPORT_DIR="$ROOT/export/web"
SHARED_START="$HOME/.agents/skills/vite-preview-auto/scripts/start-and-open.sh"
mkdir -p "$PID_DIR"

GODOT_BIN="${GODOT_BIN:-}"
if [[ -z "$GODOT_BIN" ]]; then
	if command -v godot >/dev/null 2>&1; then
		GODOT_BIN="$(command -v godot)"
	elif [[ -x /Applications/Godot.app/Contents/MacOS/Godot ]]; then
		GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"
	elif [[ -x /opt/homebrew/bin/godot ]]; then
		GODOT_BIN="/opt/homebrew/bin/godot"
	else
		echo "未找到 Godot" >&2
		exit 1
	fi
fi

MODE="web"
FORCE_EXPORT=0
NO_OPEN=0
FORCE_OPEN=0
for arg in "$@"; do
	case "$arg" in
		--editor|-e) MODE="editor" ;;
		--native|--desktop) MODE="native" ;;
		--test) MODE="test" ;;
		--export|--rebuild) FORCE_EXPORT=1; MODE="web" ;;
		--no-open) NO_OPEN=1 ;;
		--open) FORCE_OPEN=1 ;;
		--help|-h)
			echo "用法: ./start.sh [--export|--native|--editor|--test|--no-open]"
			exit 0
			;;
	esac
done

if [[ "$MODE" == "test" ]]; then
	exec "$GODOT_BIN" --headless --path "$ROOT" --script res://scripts/tests/AeroSelfTest.gd
fi

export_web() {
	mkdir -p "$EXPORT_DIR"
	echo "导出 Godot Web…"
	if ! "$GODOT_BIN" --headless --path "$ROOT" --export-release "Web" "$EXPORT_DIR/index.html"; then
		echo "Godot Web 导出失败（检查导出模板版本是否与引擎一致）" >&2
		return 1
	fi
	for f in index.html index.wasm; do
		if [[ ! -s "$EXPORT_DIR/$f" ]]; then
			echo "导出产物缺失或为空: $EXPORT_DIR/$f" >&2
			return 1
		fi
	done
}

if [[ "$MODE" == "web" ]]; then
	if [[ "$FORCE_EXPORT" -eq 1 || ! -s "$EXPORT_DIR/index.html" ]]; then
		export_web
	fi
	# 关掉旧的 python 静态服，避免和 Vite 抢预览
	if [[ -f "$PID_DIR/web.pid" ]]; then
		old="$(cat "$PID_DIR/web.pid" || true)"
		if [[ -n "${old}" ]] && kill -0 "$old" 2>/dev/null; then
			kill "$old" 2>/dev/null || true
		fi
		rm -f "$PID_DIR/web.pid" "$PID_DIR/web.port"
	fi
	PICK="$HOME/.agents/skills/vite-preview-auto/scripts/pick-port.sh"
	if [[ ! -f "$PICK" ]]; then
		echo "未找到端口选择脚本 $PICK" >&2
		exit 1
	fi
	PORT="$(bash "$PICK" "$ROOT" "${VITE_PORT:-5183}")"
	if [[ -z "$PORT" ]]; then
		echo "端口选择脚本没有返回端口: $PICK" >&2
		exit 1
	fi
	echo "$PORT" > "$ROOT/.vite-dev.port"
	URL="http://127.0.0.1:${PORT}"
	echo "$URL" > "$ROOT/.vite-dev.url"
	if [[ -f "$ROOT/.vite-dev.pid" ]]; then
		oldv="$(cat "$ROOT/.vite-dev.pid" || true)"
		if [[ -n "${oldv}" ]] && kill -0 "$oldv" 2>/dev/null; then
			if curl -s -o /dev/null --connect-timeout 1 "$URL"; then
				echo "Vite 已在运行 $URL （不新开标签）"
				exit 0
			fi
		fi
	fi
	if [[ ! -d "$ROOT/node_modules" ]]; then
		(cd "$ROOT" && npm install)
	fi
	# 0.0.0.0：IPv4 全接口；避免只绑 127.0.0.1 时部分浏览器/代理走 ::1 被拒
	nohup npm --prefix "$ROOT" run dev -- --host 0.0.0.0 --port "$PORT" >"$ROOT/.vite-dev.log" 2>&1 &
	echo $! > "$ROOT/.vite-dev.pid"
	vite_up=0
	for _ in $(seq 1 40); do
		if curl -s -o /dev/null --connect-timeout 1 "$URL"; then
			vite_up=1
			break
		fi
		sleep 0.25
	done
	if [[ "$vite_up" -eq 0 ]]; then
		echo "Vite 未在 10s 内起来（$URL），日志尾部：" >&2
		tail -n 30 "$ROOT/.vite-dev.log" >&2 || true
		exit 1
	fi
	echo "HTML 预览 $URL"
	if [[ "$NO_OPEN" -eq 0 ]]; then
		if command -v open >/dev/null 2>&1; then
			open "$URL" || echo "打不开浏览器，请手动访问 $URL" >&2
		elif command -v xdg-open >/dev/null 2>&1; then
			xdg-open "$URL" >/dev/null 2>&1 || echo "打不开浏览器，请手动访问 $URL" >&2
		else
			echo "本机没有 open/xdg-open，请手动访问 $URL" >&2
		fi
	fi
	exit 0
fi

if [[ -f "$GODOT_PID_FILE" ]]; then
	old_pid="$(cat "$GODOT_PID_FILE" || true)"
	if [[ -n "${old_pid}" ]] && kill -0 "$old_pid" 2>/dev/null; then
		echo "桌面 Godot 已在运行 pid=$old_pid"
		exit 0
	fi
	rm -f "$GODOT_PID_FILE"
fi
if [[ "$MODE" == "editor" ]]; then
	nohup "$GODOT_BIN" --path "$ROOT" --editor >"$PID_DIR/godot.log" 2>&1 &
else
	nohup "$GODOT_BIN" --path "$ROOT" >"$PID_DIR/godot.log" 2>&1 &
fi
echo $! >"$GODOT_PID_FILE"
echo "已启动 Godot ($MODE) pid=$(cat "$GODOT_PID_FILE")"
