# lakejobai-job-radar

AI 驱动的 BOSS 直聘求职雷达，作为本仓库 `resume-platform` 的独立子系统运行。

> 合规提醒：本工具仅用于个人求职辅助。不要用于批量注册、商业采集、规避平台风控或任何违反 BOSS 直聘用户协议的行为。触发平台风控时应立即停止自动化，回到平台手动操作。

## 在本平台中的定位

`apps/job-radar` 不直接嵌入简历优化/生成后端，而是作为独立服务运行：

```text
landing-page 3456  ──打开/展示状态──▶ job-radar 8010
        │                         └── /api/health /api/status /api/jobs/*
        ├──▶ resume-optimizer 5173 ──▶ backend 8000
        └──▶ resume-generator 3000
```

这样做可以把 BOSS 浏览器自动化、账号登录态和本地数据库隔离在 `apps/job-radar`，降低对简历主系统的影响。

## 功能

- Web 控制台：`http://localhost:8010`
- CLI：`lakejob`
- Playwright Firefox 自动化
- 岗位搜索、翻页扫描、候选池、投递漏斗
- 公司去重、HR 活跃度过滤、福利关键词过滤
- AI 岗位分析与聊天回复
- 本地 SQLite 数据：`.boss_profile/boss_state.db`

## 本地启动

推荐使用仓库根目录的一键脚本：

```powershell
.\start.ps1
```

仅启动后端与求职雷达：

```powershell
.\start.ps1 -NoFrontend
```

单独启动求职雷达：

```powershell
.\_run_jobradar.ps1 .
```

首次使用前需要安装 Playwright Firefox：

```powershell
backend\.venv\Scripts\python -m playwright install firefox
```

## 健康检查

```powershell
Invoke-WebRequest http://localhost:8010/api/health -UseBasicParsing
Invoke-WebRequest http://localhost:8010/api/status -UseBasicParsing
```

也可以运行平台级检查：

```powershell
powershell -File scripts\health-check.ps1
```

## CLI 安装

```powershell
cd apps\job-radar
..\..\backend\.venv\Scripts\pip install -e .
```

安装后可用：

```powershell
lakejob doctor
lakejob status
lakejob schema
lakejob search "AI Agent" --city 广州
```

CLI 约定：

- stdout 输出 JSON
- stderr 输出日志/进度
- exit code `0` 表示成功
- exit code `1` 表示失败

## 关键 API

| 方法 | 端点 | 说明 |
|---|---|---|
| GET | `/api/health` | 服务健康检查 |
| GET | `/api/status` | 浏览器与今日统计状态 |
| GET | `/api/doctor` | 环境诊断 |
| POST | `/api/system/start` | 启动浏览器 |
| POST | `/api/jobs/search` | 搜索岗位 |
| POST | `/api/jobs/scan-and-apply` | 翻页扫描并投递 |
| GET | `/api/conversations` | HR 会话列表 |
| GET | `/api/settings` | 读取配置 |
| PUT | `/api/settings` | 保存配置 |

## 数据与隐私

- 登录态与业务数据只保存在本地 `.boss_profile/`。
- `.boss_profile/` 已加入根目录 `.gitignore`，不要提交。
- AI Key 保存在本地 settings 表，不要写入 issue、截图或提交记录。

## 开发注意

- JobRadar 使用 Python 3.10+。
- 与主后端共享 `backend/.venv` 仅为了降低本地安装成本；运行时端口和数据目录相互隔离。
- 如果 8010 端口被占用，可以修改 `_run_jobradar.ps1` 或直接运行 `python boss_app.py --port <PORT>`。
