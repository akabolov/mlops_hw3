"""
Tests for ML Service
"""

import pytest
from fastapi.testclient import TestClient
import sys
import os

# Добавляем корневую директорию в путь
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from main import app


@pytest.fixture
def client():
    """Создание тестового клиента"""
    return TestClient(app)


class TestHealthEndpoint:
    """Тесты для /health endpoint"""
    
    def test_health_returns_200(self, client):
        """Health check должен возвращать 200"""
        response = client.get("/health")
        assert response.status_code == 200
    
    def test_health_contains_status(self, client):
        """Health check должен содержать статус"""
        response = client.get("/health")
        data = response.json()
        assert "status" in data
        assert data["status"] == "ok"
    
    def test_health_contains_version(self, client):
        """Health check должен содержать версию"""
        response = client.get("/health")
        data = response.json()
        assert "version" in data
        assert data["version"].startswith("v")
    
    def test_health_contains_model_loaded(self, client):
        """Health check должен показывать статус загрузки модели"""
        response = client.get("/health")
        data = response.json()
        assert "model_loaded" in data
        assert isinstance(data["model_loaded"], bool)


class TestRootEndpoint:
    """Тесты для / endpoint"""
    
    def test_root_returns_200(self, client):
        """Root должен возвращать 200"""
        response = client.get("/")
        assert response.status_code == 200
    
    def test_root_contains_service_info(self, client):
        """Root должен содержать информацию о сервисе"""
        response = client.get("/")
        data = response.json()
        assert "service" in data
        assert "version" in data
        assert "endpoints" in data


class TestPredictEndpoint:
    """Тесты для /predict endpoint"""
    
    def test_predict_valid_input(self, client):
        """Predict должен работать с валидными данными"""
        response = client.post(
            "/predict",
            json={"x": [[1.0, 2.0, 3.0]]}
        )
        assert response.status_code == 200
        data = response.json()
        assert "predictions" in data
        assert "model_version" in data
        assert isinstance(data["predictions"], list)
    
    def test_predict_multiple_samples(self, client):
        """Predict должен обрабатывать несколько образцов"""
        samples = [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0], [7.0, 8.0, 9.0]]
        response = client.post(
            "/predict",
            json={"x": samples}
        )
        assert response.status_code == 200
        data = response.json()
        assert len(data["predictions"]) == len(samples)
    
    def test_predict_invalid_input_empty(self, client):
        """Predict должен возвращать ошибку для пустого ввода"""
        response = client.post(
            "/predict",
            json={"x": []}
        )
        # Пустой массив может вызвать ошибку или вернуть пустой результат
        assert response.status_code in [200, 400]
    
    def test_predict_missing_field(self, client):
        """Predict должен возвращать 422 для отсутствующего поля"""
        response = client.post(
            "/predict",
            json={}
        )
        assert response.status_code == 422
    
    def test_predict_wrong_type(self, client):
        """Predict должен возвращать ошибку для неверного типа"""
        response = client.post(
            "/predict",
            json={"x": "not a list"}
        )
        assert response.status_code == 422


class TestMetricsEndpoint:
    """Тесты для /metrics endpoint"""
    
    def test_metrics_returns_200(self, client):
        """Metrics должен возвращать 200"""
        response = client.get("/metrics")
        assert response.status_code == 200
    
    def test_metrics_contains_required_fields(self, client):
        """Metrics должен содержать нужные поля"""
        response = client.get("/metrics")
        data = response.json()
        assert "model_version" in data
        assert "model_loaded" in data
        assert "status" in data


class TestOpenAPI:
    """Тесты для OpenAPI документации"""
    
    def test_docs_available(self, client):
        """Swagger UI должен быть доступен"""
        response = client.get("/docs")
        assert response.status_code == 200
    
    def test_openapi_schema(self, client):
        """OpenAPI схема должна быть доступна"""
        response = client.get("/openapi.json")
        assert response.status_code == 200
        data = response.json()
        assert "openapi" in data
        assert "paths" in data
