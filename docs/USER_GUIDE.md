# 使用文档

本文档面向本地开发、演示和验收人员，说明如何启动并使用简历求职工作台。

## 1. 项目包含哪些功能

本项目是一个面向大学生求职场景的本地优先求职平台，包含：

| 模块 | 默认地址 | 作用 |
|---|---|---|
| 入口页 Landing Page | http://localhost:3456 | 统一入口、服务状态、功能跳转 |
| 简历优化助手 Resume Optimizer | http://localhost:5173 | 上传已有简历，做岗位匹配、诊断、优化和排版 |
| 简历生成助手 Resume Generator | http://localhost:3000 | 从零填写信息并生成简历 |
| 后端 Resume Backend | http://localhost:8000 | 简历解析、优化、平台健康聚合等 API |
| 求职雷达 JobRadar | http://localhost:8010 | BOSS 直聘岗位搜索、候选池和投递准备控制台 |

统一服务配置位于 `config/platform.json`。入口页运行时配置由脚本生成到 `apps/landing-page/public/platform-config.json`。

## 2. 环境准备

### 2.1 必需环境

- Windows PowerShell 5.1+ 或 PowerShell 7+
- Node.js / npm（仓库使用 npm workspaces）
- Python 3.10+
- Git

### 2.2 环境变量文件

首次运行前，按需复制示例文件：

```powershell
Copy-Item backend/.env.example backend/.env
Copy-Item apps/resume-generator/.env.example apps/resume-generator/.env.local
Copy-Item apps/resume-optimizer/.env.example apps/resume-optimizer/.env.local
```

然后在本地 `.env` / `.env.local` 中填写真实密钥。注意：不要提交真实 `.env` 文件。

## 3. 一键启动

推荐使用 PowerShell：

```powershell
.\start.ps1
```

启动完成后优先打开入口页：`http://localhost:3456`。

常用参数：

```powershell
.\start.ps1 -NoBackend
.\start.ps1 -NoFrontend
npm run dev
```

Unix/macOS 环境可使用：

```bash
./start.sh
```

## 4. 使用流程

### 4.1 从入口页开始

1. 打开 `http://localhost:3456`。
2. 查看服务状态卡片，确认优化助手、生成助手、求职雷达在线。
3. 点击对应功能卡片进入子系统。

### 4.2 简历优化助手

地址：`http://localhost:5173`

建议流程：

1. 进入“岗位解析”，填写或粘贴目标岗位 JD。
2. 上传 PDF 简历。
3. 运行“简历诊断”，查看岗位适配度、问题和投递建议。
4. 进入“简历优化”，生成更适合岗位的表达。
5. 使用“简历排版”导出正式投递版。
6. 如遇接口失败，页面会显示 `code`、`request_id`、`endpoint`、`status` 等排障信息。

### 4.3 简历生成助手

地址：`http://localhost:3000`

建议流程：

1. 按页面引导填写个人信息、教育背景、项目、实习、技能等。
2. 使用岗位解析或 AI 辅助能力补充内容。
3. 生成简历草稿。
4. 对不满意的模块使用改写/润色能力。
5. 导出或复制最终内容。

### 4.4 JobRadar 求职雷达

地址：`http://localhost:8010`

建议流程：

1. 打开控制台。
2. 检查浏览器和登录状态。
3. 配置搜索条件。
4. 使用岗位搜索、候选池、聊天等功能。
5. 默认 dry-run 保护用于避免误投递；正式动作前请确认配置。

## 5. 验证项目是否正常

完整质量验证：

```powershell
npm run verify
```

运行态烟测：

```powershell
npm run smoke
```

`verify` 用于提交前检查；`smoke` 用于服务启动后的运行态检查。

## 6. 常见问题

### 页面打不开

检查端口：

```powershell
Get-NetTCPConnection -State Listen | Where-Object { $_.LocalPort -in 3000,3456,5173,8000,8010 }
```

### PowerShell 输出中文乱码

PowerShell 5.1 对 UTF-8 显示不稳定。以浏览器页面、源文件 UTF-8 内容和 `scripts/quality-gate.py` 检查结果为准。

### AI 接口不可用

检查 `.env` / `.env.local` 是否填写密钥，模型服务地址是否可访问，并记录页面或接口响应中的 `request_id`。

### 不要提交哪些文件

不要提交：`.env`、`.env.local`、`.next/`、`dist/`、`backend/data/`、JobRadar profile/reports、`artifacts/`。
