#!/bin/bash
# xiaozhi-server 启动脚本
# 同时重启 OpenClaw gateway，确保模型/配置变更立即生效

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVER_DIR="$SCRIPT_DIR/xiaozhi-server"

echo "=== 小智后台服务启动 ==="
echo "Bridge URL: ws://127.0.0.1:8080/openclaw-bridge"
echo ""

# ── IP 同步检查（固件硬编码 IP vs 当前网络 IP）─────────────────
FIRMWARE_CC="$SCRIPT_DIR/../xiaozhi-esp32-main/main/protocols/websocket_protocol.cc"
FIRMWARE_DIR="$SCRIPT_DIR/../xiaozhi-esp32-main"
SERIAL_PORT=$(ls /dev/cu.usbmodem* 2>/dev/null | head -1)

LOCAL_IP=$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null)

if [ -z "$LOCAL_IP" ]; then
    echo "⚠️  无法获取本机 IP，跳过固件 IP 检查"
else
    FW_IP=$(grep -oE 'ws://[0-9.]+:8080' "$FIRMWARE_CC" | sed 's|ws://||;s|:8080||')
    if [ "$LOCAL_IP" = "$FW_IP" ]; then
        echo "✅ 固件 IP 已匹配当前网络 ($LOCAL_IP)"
    else
        echo "⚠️  IP 不匹配！固件=$FW_IP，当前网络=$LOCAL_IP"
        read -r -p "是否立即更新固件并烧录？(y/N) " CONFIRM
        if [[ "$CONFIRM" =~ ^[Yy]$ ]]; then
            echo "更新固件 IP: $FW_IP → $LOCAL_IP"
            sed -i '' "s|ws://$FW_IP:8080|ws://$LOCAL_IP:8080|" "$FIRMWARE_CC"

            source ~/Downloads/esp-idf-v5.5.3/export.sh
            cd "$FIRMWARE_DIR"
            if [ -n "$SERIAL_PORT" ]; then
                idf.py build flash -p "$SERIAL_PORT"
            else
                echo "⚠️  未检测到串口设备，仅编译不烧录"
                idf.py build
            fi
            cd "$SCRIPT_DIR"

            echo ""
            echo "✅ 固件已更新。若设备进入配网模式（Xiaozhi-DDC9 热点），请重新配网"
            read -r -p "配网完成后按回车继续启动服务... "
        else
            echo "跳过固件更新，继续启动服务（设备可能无法连接当前网络）"
        fi
    fi
fi
echo ""
# ──────────────────────────────────────────────────────────────

# 重启 OpenClaw gateway，确保 openclaw.json 中的模型配置生效
echo "[1/2] 重启 OpenClaw gateway..."
openclaw gateway restart
# 等待 gateway 启动就绪
sleep 3
echo "[1/2] OpenClaw gateway 已重启"
echo ""

# 释放 8080 端口（如有残留旧进程）
PIDS=$(lsof -ti:8080 2>/dev/null)
if [ -n "$PIDS" ]; then
    echo "清理 8080 端口旧进程: $PIDS"
    echo "$PIDS" | xargs kill -9 2>/dev/null
    sleep 1
fi

echo "[2/2] 启动 xiaozhi-server..."
cd "$SERVER_DIR"
.venv/bin/python3 main.py
