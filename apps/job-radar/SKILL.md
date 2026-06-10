# lakejobai-job-radar Agent Skill

当用户需要搜索岗位、检查求职雷达状态、管理候选岗位或调用 BOSS 直聘自动化时，使用本工具。

## 安全边界

1. 仅用于用户本人的个人求职辅助。
2. 不要执行无限循环投递、商业采集、批量注册或规避风控。
3. 触发风控、登录异常或平台验证码时，停止自动化并提示用户手动处理。
4. 每次投递前优先确认浏览器已登录且每日上限未超。

## 快速检查

```powershell
lakejob doctor
lakejob status
lakejob schema
```

如果 `browser_running=false`，提示用户打开 `http://127.0.0.1:8010`，在设置页启动浏览器并扫码登录。

## 常用命令

```powershell
lakejob search "AI Agent" --city 广州 --welfare "双休,五险一金"
lakejob jobs --status pending --limit 20
lakejob analyze <job_url> --title "AI 应用开发工程师"
lakejob shortlist add --job-url <job_url> --title "AI 应用开发"
lakejob apply-batch
lakejob stats
```

## 输出契约

所有 CLI 命令 stdout 输出 JSON：

```json
{
  "ok": true,
  "command": "search",
  "data": [],
  "pagination": { "page": 1, "has_more": false, "total": 0 },
  "error": null
}
```

处理规则：

- `ok=true`：读取 `data`，必要时根据 `pagination` 翻页。
- `ok=false` 且 HTTP 503：服务未启动，建议运行 `lakejob server --start` 或 `./start.ps1`。
- `ok=false` 且 HTTP 500：通常是浏览器未登录或页面状态异常，提示用户进入 Web 控制台处理。
- `ok=false` 且 HTTP 429：达到每日上限，停止投递。

## 平台集成

在本 monorepo 中，入口页通过 `http://localhost:8010/api/health` 展示求职雷达状态；启动脚本 `start.ps1` 会尝试启动 JobRadar 独立窗口。
