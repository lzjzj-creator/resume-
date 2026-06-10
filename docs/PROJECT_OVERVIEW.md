# 说明文档

本文档说明简历求职工作台的定位、架构、联动方式、质量保障和安全边界，便于后续维护和二次开发。

## 1. 项目定位

本项目是一个面向大学生求职场景的 monorepo 平台，目标是把“简历生成、简历优化、岗位匹配、求职雷达”整合到一个可本地启动、可验证、可维护的工程中。

核心目标：

- 降低学生制作和优化简历的门槛。
- 用统一入口连接多个子项目，避免功能分散。
- 用健康检查和烟测保证各服务可运行。
- 用质量门禁防止乱码、密钥泄露、错误响应不一致等问题回归。

## 2. 总体架构

```text
resume-platform/
├── apps/
│   ├── landing-page/       # Vite 入口页，统一导航和服务状态
│   ├── resume-optimizer/   # Vue 3 简历优化助手
│   ├── resume-generator/   # Next.js 简历生成助手
│   └── job-radar/          # FastAPI + BOSS 自动化控制台
├── backend/                # FastAPI 主后端
├── config/platform.json    # 平台统一服务配置
├── scripts/                # 验证、烟测、配置同步、质量门禁脚本
├── docs/                   # 项目文档
├── start.ps1               # Windows 一键启动
├── start.sh                # Unix 一键启动
└── package.json            # npm workspaces / Turborepo 入口
```

## 3. 服务联动设计

### 3.1 统一配置源

`config/platform.json` 是服务地址和健康检查地址的统一配置源。入口页运行时配置通过以下脚本生成：

```powershell
python scripts/sync-landing-config.py
```

生成文件：`apps/landing-page/public/platform-config.json`。

### 3.2 后端平台健康聚合

主后端提供：

```text
GET /api/health
GET /api/platform/health
```

`/api/platform/health` 聚合检查入口页、优化助手、生成助手和 JobRadar 的运行状态，入口页和烟测都依赖该契约。

### 3.3 request id 和统一错误响应

后端、JobRadar 和生成助手 API 都引入 request id，便于跨服务定位问题。错误响应统一包含 `code`、`message`、`stage`、`retryable`、`request_id` 等字段。

## 4. 质量保障

### 4.1 本地验证入口

```powershell
npm run verify
npm run smoke
```

`verify` 聚合语法检查、质量门禁、测试和构建；`smoke` 用于服务启动后的运行态检查。

### 4.2 质量门禁

`scripts/quality-gate.py` 用于扫描 Git 可见文本文件，重点防止：

- 控制字符进入源码。
- 可见乱码或替换字符进入关键文件。
- 重复问号等可疑占位符。
- 私用 Unicode 字符造成跨平台显示不稳定。
- 真实密钥被提交。
- API 裸错误响应绕过统一错误 envelope。
- 优化助手导航图标回退到不稳定符号。
- `.gitignore` 缺少敏感文件和运行产物保护项。

### 4.3 CI

GitHub Actions 工作流运行关键检查：

- `python scripts/quality-gate.py`
- `python scripts/sync-landing-config.py --check`
- `python scripts/check-env-contract.py`
- `npm run verify`

## 5. 安全边界

真实密钥只应存在于本地或部署环境中，例如：

- `backend/.env`
- `apps/resume-generator/.env.local`
- `apps/resume-optimizer/.env.local`

示例文件 `.env.example` 用于记录变量名和默认说明，不应写入真实密钥。

JobRadar 默认强调 dry-run 保护，避免未经确认的真实投递动作。

## 6. 维护建议

1. 修改端口或服务地址时，优先改 `config/platform.json`，再运行配置同步。
2. 新增 API 路由时，保持统一错误响应和 request id。
3. 新增环境变量时，同步更新 `.env.example`，并运行 `python scripts/check-env-contract.py`。
4. 修改前端可见中文或符号后，运行 `python scripts/quality-gate.py` 并用浏览器检查真实渲染。
5. 提交前运行 `npm run verify`；启动服务后运行 `npm run smoke`。

## 7. 当前工程状态

当前工程已经具备一键启动、统一入口页、主后端健康聚合、JobRadar 独立接入、统一错误契约、环境变量示例、字符乱码与密钥泄露质量门禁、本地 verify/smoke 验证以及 GitHub Actions CI 基础检查。
