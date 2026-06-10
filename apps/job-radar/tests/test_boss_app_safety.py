import sys
from pathlib import Path
import tempfile

from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import boss_state
from boss_app import app


def setup_function(_):
    boss_state._local.conn = None
    tmp = Path(tempfile.gettempdir()) / "boss_app_dry_run_test.db"
    if tmp.exists():
        tmp.unlink()
    boss_state.DB_PATH = tmp
    boss_state.init_db()


def test_apply_is_blocked_by_default_dry_run_before_browser_requirement():
    client = TestClient(app)
    response = client.post("/api/jobs/apply", json={"job_url": "https://example.com/job"})
    assert response.status_code == 200
    payload = response.json()
    assert payload["dry_run"] is True
    assert payload["success"] is False


def test_apply_batch_is_blocked_by_default_dry_run():
    client = TestClient(app)
    response = client.post("/api/jobs/apply-batch", json={"job_urls": ["https://example.com/job"]})
    assert response.status_code == 200
    payload = response.json()
    assert payload["dry_run"] is True
    assert payload["results"][0]["dry_run"] is True
