
from services.catalogue.app import app

def test_home_endpoint():
    client = app.test_client()
    response = client.get("/")
    assert response.status_code == 200
    assert response.json["service"] == "Media Catalogue Service"


def test_health_endpoint():
    client = app.test_client()
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json["status"] == "healthy"


def test_get_all_catalogue():
    client = app.test_client()
    response = client.get("/api/catalogue")
    assert response.status_code == 200
    assert len(response.json) == 3


def test_get_existing_media():
    client = app.test_client()
    response = client.get("/api/catalogue/1")
    assert response.status_code == 200
    assert response.json["title"] == "Inception"


def test_get_non_existing_media():
    client = app.test_client()
    response = client.get("/api/catalogue/99")
    assert response.status_code == 404
    assert response.json["error"] == "Media not found"
