from api.radar_permanencia.app import app, health


def test_health_is_available_without_database():
    assert health() == {"estado": "ok", "servicio": "radar-permanencia"}


def test_openapi_registers_radar_endpoints():
    paths = app.openapi()["paths"]
    assert "/api/v1/radar/summary" in paths
    assert "/api/v1/radar/cases" in paths
    assert "/api/v1/radar/calculate" in paths
    assert "/api/v1/radar/cases/{case_id}/status" in paths
    assert "/ready" in paths
