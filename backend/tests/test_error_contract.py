from fastapi import APIRouter, HTTPException
from fastapi.testclient import TestClient
from pydantic import BaseModel

from app.core.errors import raise_api_error
from app.main import create_app


class DemoPayload(BaseModel):
    value: int


def _client_with_error_routes() -> TestClient:
    app = create_app()
    router = APIRouter()

    @router.get('/plain-error')
    def plain_error():
        raise HTTPException(status_code=404, detail='missing demo')

    @router.get('/structured-error')
    def structured_error():
        raise_api_error(403, 'demo_forbidden', 'Demo forbidden', {'reason': 'test'}, retryable=False)

    @router.post('/validation-error')
    def validation_error(_: DemoPayload):
        return {'ok': True}

    app.include_router(router, prefix='/test')
    return TestClient(app)


def test_request_id_is_returned_on_success():
    client = TestClient(create_app())
    response = client.get('/api/health', headers={'X-Request-ID': 'req-enterprise-1'})
    assert response.status_code == 200
    assert response.headers['X-Request-ID'] == 'req-enterprise-1'


def test_plain_http_error_uses_enterprise_envelope():
    client = _client_with_error_routes()
    response = client.get('/test/plain-error', headers={'X-Request-ID': 'req-plain'})
    assert response.status_code == 404
    payload = response.json()
    assert payload == {
        'code': 'http_error',
        'stage': 'http_error',
        'message': 'missing demo',
        'detail': 'missing demo',
        'retryable': False,
        'request_id': 'req-plain',
    }
    assert response.headers['X-Request-ID'] == 'req-plain'


def test_structured_http_error_preserves_code_and_retryable():
    client = _client_with_error_routes()
    response = client.get('/test/structured-error', headers={'X-Request-ID': 'req-structured'})
    assert response.status_code == 403
    payload = response.json()
    assert payload['code'] == 'demo_forbidden'
    assert payload['stage'] == 'demo_forbidden'
    assert payload['message'] == 'Demo forbidden'
    assert payload['detail'] == {'reason': 'test'}
    assert payload['retryable'] is False
    assert payload['request_id'] == 'req-structured'


def test_validation_error_uses_enterprise_envelope():
    client = _client_with_error_routes()
    response = client.post('/test/validation-error', json={}, headers={'X-Request-ID': 'req-validation'})
    assert response.status_code == 422
    payload = response.json()
    assert payload['code'] == 'request_validation_failed'
    assert payload['stage'] == 'request_validation_failed'
    assert payload['message'] == 'Request validation failed'
    assert payload['retryable'] is False
    assert payload['request_id'] == 'req-validation'
    assert isinstance(payload['detail'], list)
