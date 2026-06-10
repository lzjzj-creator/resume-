import os
import shutil
import time
import json
from contextlib import asynccontextmanager
from functools import lru_cache
from pathlib import Path
from urllib.request import Request as UrlRequest
from urllib.request import urlopen

from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.api.resume_routes import router as resume_router
from app.core.errors import error_payload, payload_from_http_exception, request_id_from_request
from app.core.logging import RequestIdMiddleware, configure_logging, log_event
from app.db.connection import close_postgres_pool, using_postgres
from app.db.init_db import init_db


load_dotenv()

configure_logging()


@lru_cache(maxsize=1)
def platform_config() -> dict:
    root_dir = Path(__file__).resolve().parents[2]
    config_path = root_dir / "config" / "platform.json"
    if not config_path.exists():
        return {"services": {}}
    return json.loads(config_path.read_text(encoding="utf-8-sig"))


def platform_service_url(key: str, field: str, fallback: str) -> str:
    env_name = f"PLATFORM_{key.upper()}_{'HEALTH_URL' if field == 'healthUrl' else 'URL'}"
    env_value = os.getenv(env_name, "").strip()
    if env_value:
        return env_value
    services = platform_config().get("services", {})
    return services.get(key, {}).get(field) or services.get(key, {}).get("url") or fallback


@asynccontextmanager
async def lifespan(_: FastAPI):
    try:
        yield
    finally:
        close_postgres_pool()


def setup_database_file() -> None:
    """Prepare a writable SQLite database for local/Zeabur deployments.

    When a persistent `/data` directory is available, copy the bundled starter
    database there once. Local development falls back to RESUME_DB_PATH or
    `backend/data/resume.db`.
    """
    target_db_path = "/data/resume.db"
    base_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    source_db_path = os.path.join(base_dir, "data", "resume.db")

    try:
        os.makedirs(os.path.dirname(target_db_path), exist_ok=True)
    except Exception as exc:
        log_event(20, "database_data_dir_unavailable", error=str(exc))
        return

    if os.path.exists(target_db_path):
        log_event(20, "database_persistent_file_detected")
        return

    if not os.path.exists(source_db_path):
        log_event(20, "database_starter_not_found", path=source_db_path)
        return

    try:
        shutil.copy2(source_db_path, target_db_path)
        log_event(20, "database_starter_copied", path=target_db_path)
    except Exception as exc:
        log_event(30, "database_copy_failed", error=str(exc))


def _probe_http_service(name: str, url: str, timeout_seconds: float = 1.5) -> dict:
    started_at = time.perf_counter()
    try:
        request = UrlRequest(url, headers={"User-Agent": "resume-platform-health/1.0"})
        with urlopen(request, timeout=timeout_seconds) as response:
            latency_ms = round((time.perf_counter() - started_at) * 1000)
            status_code = int(response.getcode())
            return {
                "name": name,
                "url": url,
                "status": "online" if 200 <= status_code < 500 else "degraded",
                "status_code": status_code,
                "latency_ms": latency_ms,
                "error": None,
            }
    except Exception as exc:
        latency_ms = round((time.perf_counter() - started_at) * 1000)
        return {
            "name": name,
            "url": url,
            "status": "offline",
            "status_code": None,
            "latency_ms": latency_ms,
            "error": str(exc),
        }


def create_app() -> FastAPI:
    if not using_postgres():
        setup_database_file()

    app = FastAPI(title="Recruitment Matching API", version="2.1.0", lifespan=lifespan)

    raw_origins = os.getenv("ALLOWED_ORIGINS", "").strip()
    if raw_origins:
        origins = [item.strip() for item in raw_origins.split(",") if item.strip()]
        allow_credentials = True
    else:
        origins = ["*"]
        allow_credentials = False

    app.add_middleware(RequestIdMiddleware)

    app.add_middleware(
        CORSMiddleware,
        allow_origins=origins,
        allow_credentials=allow_credentials,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    init_db()
    app.include_router(resume_router, prefix="/api")

    @app.get("/api/health")
    def health_check():
        return {"status": "ok", "service": "recruitment-matching-api"}

    @app.get("/api/platform/health")
    def platform_health():
        services = {
            "backend": {
                "name": "Resume Backend",
                "url": platform_service_url("backend", "healthUrl", "http://localhost:8000/api/health"),
                "status": "online",
                "status_code": 200,
                "latency_ms": 0,
                "error": None,
            },
            "landing": _probe_http_service(
                "Landing Page",
                platform_service_url("landing", "url", "http://localhost:3456"),
            ),
            "optimizer": _probe_http_service(
                "Resume Optimizer",
                platform_service_url("optimizer", "url", "http://localhost:5173"),
            ),
            "generator": _probe_http_service(
                "Resume Generator",
                platform_service_url("generator", "url", "http://localhost:3000"),
            ),
            "job_radar": _probe_http_service(
                "Job Radar",
                platform_service_url("jobRadar", "healthUrl", "http://localhost:8010/api/health"),
            ),
        }
        online_count = sum(1 for service in services.values() if service["status"] == "online")
        required_keys = {"backend", "optimizer", "generator", "job_radar"}
        required_online = all(services[key]["status"] == "online" for key in required_keys)
        return {
            "status": "ok" if required_online else "degraded",
            "service": "resume-platform",
            "online_count": online_count,
            "total_count": len(services),
            "services": services,
        }

    @app.exception_handler(HTTPException)
    async def http_exception_handler(request: Request, exc: HTTPException) -> JSONResponse:
        payload = payload_from_http_exception(request, exc)
        log_event(30 if exc.status_code >= 500 else 20, "http_exception", status_code=exc.status_code, code=payload["code"], path=request.url.path)
        return JSONResponse(status_code=exc.status_code, content=payload, headers={"X-Request-ID": payload["request_id"]})

    @app.exception_handler(RequestValidationError)
    async def request_validation_exception_handler(request: Request, exc: RequestValidationError) -> JSONResponse:
        payload = error_payload(
            status_code=422,
            stage="request_validation_failed",
            message="Request validation failed",
            detail=exc.errors(),
            retryable=False,
            request_id=request_id_from_request(request),
        )
        log_event(20, "request_validation_failed", status_code=422, path=request.url.path)
        return JSONResponse(status_code=422, content=payload, headers={"X-Request-ID": payload["request_id"]})

    @app.exception_handler(Exception)
    async def unhandled_exception_handler(request: Request, exc: Exception) -> JSONResponse:
        payload = error_payload(
            status_code=500,
            stage="internal_error",
            message="Internal server error. Check backend logs for details.",
            detail=str(exc),
            retryable=True,
            request_id=request_id_from_request(request),
        )
        log_event(40, "unhandled_exception", status_code=500, path=request.url.path, error=str(exc))
        return JSONResponse(status_code=500, content=payload, headers={"X-Request-ID": payload["request_id"]})

    return app


app = create_app()
