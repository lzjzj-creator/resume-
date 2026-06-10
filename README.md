# Resume Platform

A local-first resume and job-search platform for student job seekers. The repository is a monorepo with three frontend apps, one FastAPI backend, and an isolated JobRadar service.

## Documentation

- [使用文档](docs/USER_GUIDE.md)：本地启动、功能使用、验证和常见问题。
- [说明文档](docs/PROJECT_OVERVIEW.md)：项目定位、架构联动、质量保障和安全边界。
## Services

| Service | URL | Purpose |
|---|---:|---|
| Landing Page | http://localhost:3456 | Unified entry and health dashboard |
| Resume Optimizer | http://localhost:5173 | Upload, diagnose, optimize, and match resumes |
| Resume Generator | http://localhost:3000 | Build a resume from structured intake |
| Resume Backend | http://localhost:8000 | Resume APIs and platform health aggregation |
| JobRadar | http://localhost:8010 | BOSS job radar automation console |

Shared service URLs are defined in `config/platform.json`. The landing runtime config is generated from it into `apps/landing-page/public/platform-config.json`.

## Start locally

```powershell
.\start.ps1
```

Useful variants:

```powershell
.\start.ps1 -NoBackend
.\start.ps1 -NoFrontend
npm run dev
```

## Verification

Run the full local gate before handing off changes:

```powershell
npm run verify
```

This runs:

- PowerShell syntax checks
- control-character and mojibake scans
- landing config contract
- environment variable contract
- repository quality gate / secret scan
- backend pytest
- JobRadar pytest
- resume-generator vitest
- frontend production builds

Run runtime smoke checks after the services are started:

```powershell
npm run smoke
```

Smoke validates health endpoints, platform aggregation, landing runtime config, request-id propagation, JobRadar UI contract, and the resume-generator `role-parse -> resume-generate` API flow.

## Environment files

Copy the relevant examples before local development:

- `backend/.env.example` -> `backend/.env`
- `apps/resume-generator/.env.example` -> `apps/resume-generator/.env.local`
- `apps/resume-optimizer/.env.example` -> `apps/resume-optimizer/.env.local`

Never commit real `.env` files or API keys. `python scripts/check-env-contract.py` ensures env vars referenced by code are documented in the example files.

## CI

GitHub Actions runs the same critical gates on Windows:

- `python scripts/quality-gate.py`
- `python scripts/sync-landing-config.py --check`
- `python scripts/check-env-contract.py`
- `npm run verify`

## Safety notes

- Do not bulk-delete files or directories.
- Keep PowerShell scripts UTF-8 compatible.
- Keep generated/runtime data out of git (`.env`, `.next`, `dist`, `backend/data`, JobRadar profiles/reports).

