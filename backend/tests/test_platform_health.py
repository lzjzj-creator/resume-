from fastapi.testclient import TestClient

from app.main import create_app


def test_platform_health_contract_when_neighbor_services_are_down():
    client = TestClient(create_app())
    response = client.get('/api/platform/health')
    assert response.status_code == 200
    payload = response.json()
    assert payload['service'] == 'resume-platform'
    assert payload['status'] in {'ok', 'degraded'}
    assert payload['total_count'] == 5
    assert set(payload['services']) == {'backend', 'landing', 'optimizer', 'generator', 'job_radar'}
    assert payload['services']['backend']['status'] == 'online'
    for service in payload['services'].values():
        assert {'name', 'url', 'status', 'status_code', 'latency_ms', 'error'} <= set(service)
