
# Resume Platform 企业级改造审计与路线图

日期：2026-06-10

## 目标

把“简历优化 + 简历生成 + 入口页 + 求职雷达 + Python 后端”的本地 monorepo 提升为可启动、可验证、可观测、可维护的企业级项目。

## 服务拓扑

```mermaid
flowchart LR
  Landing[入口页 localhost:3456] --> Optimizer[简历优化助手 localhost:5173]
  Landing --> Generator[简历生成助手 localhost:3000]
  Landing --> Radar[求职雷达 localhost:8010]
  Optimizer --> Backend[FastAPI 主后端 localhost:8000]
  Backend --> Health[/api/platform/health]
```

## 企业级验收标准

- 编码：用户可见中文无乱码，源码和文档使用 UTF-8。
- 启动：一键启动全部服务，失败时有可操作提示。
- 联动：入口页能进入所有子系统，并通过聚合健康接口展示状态。
- 安全：真实 API key、.env、本地数据库和浏览器 profile 不进 Git。
- 可观测：主后端和 JobRadar 都具备 request_id、结构化日志和统一错误 envelope。
- 可验证：`npm run verify` 覆盖仓库质量门禁、后端测试、JobRadar 测试、Vitest 和前端构建。

## 改造记录

### 第一轮：基础联动

1. 将 JobRadar 接入 `apps/job-radar`。
2. 入口页提供优化助手、生成助手、求职雷达三个入口。
3. `start.ps1` 编排主后端、JobRadar 和三个前端服务。

### 第二轮：配置和验证基线

1. 新增 `config/platform.json` 统一服务 URL 和端口。
2. 新增 `scripts/verify.ps1` 和 `scripts/health-check.ps1`。
3. JobRadar 默认启用 dry-run，阻止未确认的真实投递。

### 第四轮：主后端错误契约

1. 新增 `backend/app/core/errors.py`，统一 `code`、`stage`、`message`、`detail`、`retryable`、`request_id`。
2. 新增 `backend/app/core/logging.py`，支持 `X-Request-ID` 透传和结构化请求日志。
3. 新增 `backend/tests/test_error_contract.py`。

### 第五轮：仓库级质量门禁和密钥脱敏

1. 新增 `scripts/quality-gate.py`，扫描 Git 已跟踪文件和未忽略新文件。
2. 检查 UTF-8、控制字符、乱码 marker、.env 和疑似密钥。
3. 脱敏 `backend/config/siliconflow.json` 中的真实 API key。
4. CI 在依赖安装前运行质量门禁。

### 第六轮：入口页乱码修复和联动烟测

1. 重写 `apps/landing-page/index.html` 用户可见中文。
2. `scripts/smoke.ps1` 新增 `Platform aggregate contract` 和 `Landing link contract`。

### 第七轮：JobRadar 错误契约

1. JobRadar 新增 `RequestIdMiddleware`。
2. JobRadar 返回与主后端同构的错误 envelope。
3. 新增 `apps/job-radar/tests/test_boss_app_error_contract.py`。

### 第八轮：前端错误可见化（进行中）

1. 优化助手 API 客户端已读取顶层 `code`、`request_id` 和 `X-Request-ID`。
2. 优化助手关键错误提示增加“排障信息”，展示 `code`、`request_id`、`endpoint` 和 `status`。
3. 质量门禁增加连续问号型乱码检查。

## 复验命令

```powershell
python scripts\quality-gate.py
npm run verify
powershell -ExecutionPolicy Bypass -File scripts\smoke.ps1
```
