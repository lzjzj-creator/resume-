from pathlib import Path
import tempfile
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import boss_state
from boss_state import (
    _normalize_company_name,
    has_company_been_applied,
    add_application,
    update_application_status,
    clean_open_positions,
    is_dry_run_enabled,
    get_setting,
)


def u(value: str) -> str:
    if all(ord(ch) < 128 for ch in value):
        return value.encode("ascii").decode("unicode_escape")
    return value


def setup_module(module):
    conn = getattr(boss_state._local, "conn", None)
    if conn is not None:
        conn.close()
    boss_state._local.conn = None
    tmp = Path(tempfile.gettempdir()) / "boss_state_test.db"
    if tmp.exists():
        try:
            tmp.unlink()
        except PermissionError:
            tmp = Path(tempfile.gettempdir()) / f"boss_state_test_{id(module)}.db"
    boss_state.DB_PATH = tmp
    boss_state.init_db()


def test_normalize_company_name():
    assert _normalize_company_name(u("\u5b57\u8282\u8df3\u52a8\u6709\u9650\u516c\u53f8")) == u("\u5b57\u8282\u8df3\u52a8")
    assert _normalize_company_name(u("\u963f\u91cc\u5df4\u5df4\uff08\u4e2d\u56fd\uff09\u96c6\u56e2")) == u("\u963f\u91cc\u5df4\u5df4")
    assert _normalize_company_name(" " + u("\u5c0f\u7c73\u79d1\u6280") + " ") == u("\u5c0f\u7c73")


def test_has_company_been_applied_exact_then_fuzzy():
    company = u("\u5b57\u8282\u8df3\u52a8")
    r = has_company_been_applied(company)
    assert r["applied"] is False

    aid = add_application({"title": "AI Engineer", "company": company, "url": "https://example.com/j1"})
    update_application_status(aid, "applied")

    assert has_company_been_applied(company)["applied"] is True
    assert has_company_been_applied(company)["count"] == 1
    assert has_company_been_applied(company + u("\u6709\u9650\u516c\u53f8"))["applied"] is True
    assert has_company_been_applied(u("\u5b57\u8282\u5916\u5305"))["applied"] is False


def test_has_company_been_applied_with_company_id():
    aid = add_application({
        "title": "Backend Engineer",
        "company": u("\u534e\u4e3a\u6280\u672f\u6709\u9650\u516c\u53f8"),
        "company_id": "huawei_123",
        "url": "https://example.com/j2",
    })
    update_application_status(aid, "applied")

    assert has_company_been_applied(u("\u534e\u4e3a"), "huawei_123")["applied"] is True
    assert has_company_been_applied(u("\u534e\u4e3a"), "huawei_999")["applied"] is False


def test_clean_open_positions_filters_salary_and_ui_noise():
    raw = "5-7K" + u("\u3001") + "5-10K" + u("\u3001") + "3-5K" + u("\u3001\u804c\u4f4d\u641c\u7d22\u3001") + "AI Agent" + u("\u5f00\u53d1\u5de5\u7a0b\u5e08\u3001\u7535\u5546\u8fd0\u8425\u3001\u66f4\u591a")
    positions, count = clean_open_positions(raw)
    assert count == 2
    assert positions == "AIAgent" + u("\u5f00\u53d1\u5de5\u7a0b\u5e08\u3001\u7535\u5546\u8fd0\u8425")


def test_dry_run_default_is_enabled():
    assert get_setting("job_radar_dry_run") == "true"
    assert is_dry_run_enabled() is True
