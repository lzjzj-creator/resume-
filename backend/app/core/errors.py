from __future__ import annotations

from typing import Any, Mapping

from fastapi import HTTPException, Request

DEFAULT_ERROR_MESSAGES = {
    400: "Bad request",
    401: "Authentication required",
    403: "Access denied",
    404: "Resource not found",
    409: "Conflict",
    422: "Request validation failed",
    429: "Too many requests",
    500: "Internal server error",
    502: "Upstream service error",
    503: "Service unavailable",
    504: "Gateway timeout",
}


def request_id_from_request(request: Request | None) -> str:
    if request is None:
        return ""
    return str(getattr(request.state, "request_id", "") or "")


def normalize_error_code(stage: str | None, status_code: int) -> str:
    raw = (stage or "").strip().lower().replace("-", "_").replace(" ", "_")
    if raw:
        return raw
    return f"http_{status_code}"


def error_payload(
    *,
    status_code: int,
    stage: str | None = None,
    message: str | None = None,
    detail: Any = None,
    retryable: bool | None = None,
    request_id: str = "",
    code: str | None = None,
) -> dict[str, Any]:
    stable_stage = stage or normalize_error_code(code, status_code)
    stable_code = code or normalize_error_code(stable_stage, status_code)
    if message is None or message == "":
        message = DEFAULT_ERROR_MESSAGES.get(status_code, "Request failed")
    if retryable is None:
        retryable = status_code in {408, 429, 500, 502, 503, 504}
    return {
        "code": stable_code,
        "stage": stable_stage,
        "message": message,
        "detail": detail,
        "retryable": bool(retryable),
        "request_id": request_id,
    }


def payload_from_http_exception(request: Request, exc: HTTPException) -> dict[str, Any]:
    detail = exc.detail
    if isinstance(detail, Mapping):
        stage = str(detail.get("stage") or detail.get("code") or "http_error")
        return error_payload(
            status_code=exc.status_code,
            stage=stage,
            code=str(detail.get("code") or stage),
            message=str(detail.get("message") or DEFAULT_ERROR_MESSAGES.get(exc.status_code, "Request failed")),
            detail=detail.get("detail", detail),
            retryable=bool(detail.get("retryable", exc.status_code >= 500)),
            request_id=request_id_from_request(request),
        )
    return error_payload(
        status_code=exc.status_code,
        stage="http_error",
        message=str(detail),
        detail=detail,
        retryable=exc.status_code >= 500,
        request_id=request_id_from_request(request),
    )


def raise_api_error(
    status_code: int,
    stage: str,
    message: str,
    detail: Any,
    retryable: bool = True,
) -> None:
    raise HTTPException(
        status_code=status_code,
        detail={
            "code": normalize_error_code(stage, status_code),
            "stage": stage,
            "message": message,
            "detail": detail,
            "retryable": retryable,
        },
    )
