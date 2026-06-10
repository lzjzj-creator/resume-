import sys
from pathlib import Path
import tempfile

from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import boss_state
from boss_app import app


def setup_function(_):
    boss_state._local.conn = None
    tmp = Path(tempfile.gettempdir()) / "boss_app_error_contract_test.db"
    if tmp.exists():
        tmp.unlink()
    boss_state.DB_PATH = tmp
    boss_state.init_db()


def test_job_radar_health_returns_request_id_header():
    client = TestClient(app)
    response = client.get("/api/health", headers={"X-Request-ID": "jr-req-1"})
    assert response.status_code == 200
    assert response.headers["X-Request-ID"] == "jr-req-1"
    payload = response.json()
    assert payload["service"] == "job-radar"


def test_job_radar_http_exception_uses_enterprise_envelope():
    client = TestClient(app)
    response = client.post("/api/system/heartbeat", headers={"X-Request-ID": "jr-http"})
    assert response.status_code == 503
    payload = response.json()
    assert payload["code"] == "job_radar_http_error"
    assert payload["stage"] == "job_radar_http_error"
    assert payload["message"]
    assert payload["detail"]
    assert payload["retryable"] is True
    assert payload["request_id"] == "jr-http"
    assert response.headers["X-Request-ID"] == "jr-http"


def test_job_radar_validation_error_uses_enterprise_envelope():
    client = TestClient(app)
    response = client.post("/api/jobs/apply", json={}, headers={"X-Request-ID": "jr-validation"})
    assert response.status_code == 422
    payload = response.json()
    assert payload["code"] == "job_radar_request_validation_failed"
    assert payload["stage"] == "job_radar_request_validation_failed"
    assert payload["message"] == "Request validation failed"
    assert payload["retryable"] is False
    assert payload["request_id"] == "jr-validation"
    assert isinstance(payload["detail"], list)
