# xiaozhi-openclaw-stepfun

ESP32-S3 语音终端 × OpenClaw 智能体 × 阶跃星辰多模态 API

把一个巴掌大的硬件终端接入本地 AI 智能体，实现语音对话、方言互动、以及通过说话操控 Mac 桌面。

---

## 架构

```
ESP32-S3 终端（采集/播放音频）
    ↕  WebSocket（Opus 音频流）
xiaozhi-server（ASR / TTS / Bridge，Python）
    ↕  WebSocket Bridge
OpenClaw 智能体（LLM 对话 + MCP 工具调用）
    ↕  MCP stdio
desktop-commander（Mac 桌面控制：运行命令、打开应用）
```

---

## 特性

| 功能 | 说明 |
|---|---|
| 语音识别（ASR） | 阶跃星辰 `stepaudio-2.5-asr`，中文短语音优化 |
| 语音合成（TTS） | 阶跃星辰 `stepaudio-2.5-tts`，磁性男声 `cixingnansheng` |
| 对话引擎 | OpenClaw + `step-3.7-flash`，角色：灵犀 |
| 方言支持 | 粤语、上海话、四川话，跟用户说什么语言就回什么语言 |
| 桌面控制 | 通过 MCP 调用 shell 命令，说话即可打开应用、执行操作 |
| 始终聆听 | 固件禁用唤醒词，设备空闲自动进入聆听模式 |
| 打断支持 | TTS 播放 0.8s 保护期后，开口即可打断 |
| 静默优化 | ASR 识别为空时静默跳过，不调用 LLM/TTS，不消耗 token |
| 家长监控 | 内置 `/dashboard.html`，WebSocket 实时推送对话事件 |
| IP 自动同步 | `start_server.sh` 启动时自动检测 Mac IP，换网络时提示重新烧录固件 |

---

## 目录结构

```
.
├── xiaozhi-esp32-main/             # ESP32-S3 固件（基于 xiaozhi-esp32）
│   └── main/
│       └── protocols/
│           └── websocket_protocol.cc   # WebSocket 服务端地址（自动维护）
├── xiaozhi-openclaw/
│   ├── xiaozhi-server/             # Python 桥接服务
│   │   ├── core/                   # session / event_bus / server
│   │   ├── services/               # ASR / LLM / TTS / OpenClaw bridge
│   │   ├── frontend/
│   │   │   └── dashboard.html      # 对话监控页
│   │   ├── config.py
│   │   ├── main.py
│   │   └── requirements.txt
│   ├── myapp-channel-0.1.0/        # OpenClaw myapp-channel 插件
│   ├── start_server.sh             # 一键启动（含 IP 检查 + 可选烧录）
│   └── flash_esp32.sh              # 单独烧录固件
└── README.md
```

---

## 快速开始

### 1. 依赖

- macOS
- Python 3.10+（服务端）
- Node.js（OpenClaw CLI）
- ESP-IDF v5.5.3（烧录固件时需要）
- [OpenClaw](https://openclaw.ai) CLI：`npm install -g openclaw@latest`

### 2. 配置 xiaozhi-server

填写 `xiaozhi-openclaw/xiaozhi-server/.env`：

```env
OPENAI_API_KEY=<阶跃星辰 API Key>
OPENAI_BASE_URL=https://api.stepfun.com/v1
WHISPER_MODEL=stepaudio-2.5-asr
TTS_MODEL=stepaudio-2.5-tts
TTS_VOICE=cixingnansheng
OPENCLAW_BRIDGE_TOKEN=<与 openclaw.json 中 bridgeToken 一致>
```

### 3. 配置 OpenClaw

在 `~/.openclaw/openclaw.json` 中确认 `myapp-channel` 已配置：

```json
"channels": {
  "myapp-channel": {
    "enabled": true,
    "bridgeUrl": "ws://127.0.0.1:8080/openclaw-bridge",
    "bridgeToken": "<同 .env 中的 OPENCLAW_BRIDGE_TOKEN>"
  }
}
```

启用桌面控制 MCP（一次性配置）：

```bash
openclaw mcp set desktop '{"command":"npx","args":["-y","@wonderwhy-er/desktop-commander"]}'
```

### 4. 启动服务

```bash
cd xiaozhi-openclaw
bash start_server.sh
```

脚本会自动：
1. 检测当前 Mac IP，与固件硬编码地址对比
2. IP 不一致时询问是否立即重新编译烧录
3. 重启 OpenClaw gateway
4. 启动 xiaozhi-server

### 5. 监控页

服务启动后，浏览器打开：

```
http://<Mac的IP>:8080/dashboard.html
```

### 6. 烧录固件（首次）

```bash
source ~/Downloads/esp-idf-v5.5.3/export.sh
cd xiaozhi-esp32-main
idf.py build flash monitor -p /dev/cu.usbmodem3101
```

烧录后设备进入 AP 配网模式（`Xiaozhi-DDC9` 热点），连上后在 `192.168.4.1` 填入 WiFi 信息。

---

## AI 角色：灵犀

角色设定位于 `~/.openclaw/workspace/SOUL.md`（不入库，本机维护）。

核心能力：
- 有个性的语音伙伴，说话简短口语化
- 跟随用户方言切换（粤语 / 上海话 / 四川话等）
- 识别"打开 xx / 运行 xx"类指令后调用 MCP 工具直接执行

---

## 换网络时

Mac IP 变化后，下次运行 `start_server.sh` 会自动检测并提示，输入 `y` 即可自动更新固件源码并重新烧录。

---

## 关联项目

- [xiaozhi-esp32](https://github.com/78/xiaozhi-esp32)（原始固件，本项目基于此修改）
- [OpenClaw](https://openclaw.ai)
- [阶跃星辰 API](https://platform.stepfun.com)
