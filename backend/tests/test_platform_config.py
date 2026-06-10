from app.main import platform_service_url


def test_platform_service_url_reads_shared_config():
    assert platform_service_url('jobRadar', 'healthUrl', 'fallback').endswith('/api/health')
    assert platform_service_url('landing', 'url', 'fallback') == 'http://localhost:3456'
