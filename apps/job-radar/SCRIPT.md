# 操作脚本示例

## 启动

```powershell
.\start.ps1
```

## 检查所有本地服务

```powershell
powershell -File scripts\health-check.ps1
```

## 单独检查 JobRadar

```powershell
Invoke-WebRequest http://localhost:8010/api/health -UseBasicParsing
Invoke-WebRequest http://localhost:8010/api/status -UseBasicParsing
```

## CLI 示例

```powershell
lakejob doctor
lakejob status
lakejob search "AI Agent" --city 广州
```
