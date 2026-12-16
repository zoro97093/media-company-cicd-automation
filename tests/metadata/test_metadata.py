
from services.metadata.app import app


def test_home_endpoint():
    client = app.test_client()
    response = client.get("/")
    assert response.status_code == 200
    assert response.json["service"] == "Media Metadata Service"


def test_health_endpoint():
    client = app.test_client()
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json["status"] == "healthy"


def test_get_all_metadata():
    client = app.test_client()
    response = client.get("/api/metadata")
    assert response.status_code == 200
    assert len(response.json) == 3


def test_get_existing_metadata():
    client = app.test_client()
    response = client.get("/api/metadata/1")
    assert response.status_code == 200
    assert response.json["language"] == "English"


def test_get_non_existing_metadata():
    client = app.test_client()
    response = client.get("/api/metadata/99")
    assert response.status_code == 404
    assert response.json["error"] == "Metadata not found"
