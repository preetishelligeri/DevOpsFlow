import pytest

from app.main import create_app


@pytest.fixture()
def client():
    return create_app().test_client()


def test_index(client):
    r = client.get("/")
    assert r.status_code == 200
    assert r.get_json()["message"] == "DevOpsFlow is running"


def test_health_ok(client):
    r = client.get("/health")
    assert r.status_code == 200
    assert r.get_json()["status"] == "ok"


def test_health_unhealthy_flag(monkeypatch):
    monkeypatch.setenv("FORCE_UNHEALTHY", "1")
    r = create_app().test_client().get("/health")
    assert r.status_code == 500
    assert r.get_json()["status"] == "unhealthy"


def test_version_reads_env(monkeypatch):
    monkeypatch.setenv("APP_VERSION", "1.2.3")
    monkeypatch.setenv("GIT_SHA", "abc1234")
    monkeypatch.setenv("APP_ENV", "production")
    body = create_app().test_client().get("/version").get_json()
    assert body == {"version": "1.2.3", "git_sha": "abc1234", "environment": "production"}


def test_unknown_route_404(client):
    assert client.get("/nope").status_code == 404
