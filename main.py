"""
ML Service with REST API
Endpoints: /health, /predict
"""

import os
import pickle
import logging
from typing import List, Optional
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
import numpy as np

# Настройка логирования
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Глобальная переменная для модели
model = None
MODEL_PATH = os.getenv("MODEL_PATH", "models/model.pkl")
MODEL_VERSION = os.getenv("MODEL_VERSION", "v1.0.0")


class PredictRequest(BaseModel):
    """Схема запроса для предсказания"""
    x: List[List[float]]  # Матрица признаков [[f1, f2, f3], [f1, f2, f3], ...]
    
    class Config:
        json_schema_extra = {
            "example": {
                "x": [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0]]
            }
        }


class PredictResponse(BaseModel):
    """Схема ответа предсказания"""
    predictions: List[float]
    model_version: str


class HealthResponse(BaseModel):
    """Схема ответа health check"""
    status: str
    version: str
    model_loaded: bool


def load_model():
    """Загрузка модели из файла"""
    global model
    try:
        with open(MODEL_PATH, "rb") as f:
            model = pickle.load(f)
        logger.info(f"Model loaded successfully from {MODEL_PATH}")
        return True
    except FileNotFoundError:
        logger.warning(f"Model file not found at {MODEL_PATH}. Using dummy model.")
        # Создаем dummy модель для демонстрации
        from sklearn.linear_model import LinearRegression
        model = LinearRegression()
        model.coef_ = np.array([1.0, 1.0, 1.0])
        model.intercept_ = 0.0
        return True
    except Exception as e:
        logger.error(f"Error loading model: {e}")
        return False


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Lifecycle management - загрузка модели при старте"""
    load_model()
    yield
    logger.info("Shutting down service")


app = FastAPI(
    title="ML Inference Service",
    description="REST API для инференса ML модели",
    version=MODEL_VERSION,
    lifespan=lifespan
)


@app.get("/health", response_model=HealthResponse, tags=["Health"])
def health():
    """
    Health check endpoint.
    Возвращает статус сервиса и версию модели.
    """
    return HealthResponse(
        status="ok",
        version=MODEL_VERSION,
        model_loaded=model is not None
    )


@app.get("/", tags=["Info"])
def root():
    """Root endpoint с информацией о сервисе"""
    return {
        "service": "ML Inference Service",
        "version": MODEL_VERSION,
        "endpoints": {
            "health": "/health",
            "predict": "/predict",
            "docs": "/docs"
        }
    }


@app.post("/predict", response_model=PredictResponse, tags=["Inference"])
def predict(request: PredictRequest):
    """
    Endpoint для выполнения предсказаний.
    
    Принимает матрицу признаков и возвращает предсказания модели.
    """
    if model is None:
        raise HTTPException(
            status_code=503,
            detail="Model not loaded. Service unavailable."
        )
    
    try:
        # Преобразуем входные данные в numpy array
        X = np.array(request.x)
        
        # Валидация размерности
        if X.ndim == 1:
            X = X.reshape(1, -1)
        
        # Выполняем предсказание
        predictions = model.predict(X)
        
        logger.info(f"Prediction made for {len(X)} samples")
        
        return PredictResponse(
            predictions=predictions.tolist(),
            model_version=MODEL_VERSION
        )
        
    except Exception as e:
        logger.error(f"Prediction error: {e}")
        raise HTTPException(
            status_code=400,
            detail=f"Prediction failed: {str(e)}"
        )


@app.get("/metrics", tags=["Monitoring"])
def metrics():
    """Простые метрики для мониторинга"""
    return {
        "model_version": MODEL_VERSION,
        "model_loaded": model is not None,
        "status": "healthy" if model is not None else "degraded"
    }


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8080)
