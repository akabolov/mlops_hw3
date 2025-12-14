# Multi-stage build для оптимизации размера образа
FROM python:3.11-slim as builder

WORKDIR /app

# Устанавливаем зависимости для сборки
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc \
    && rm -rf /var/lib/apt/lists/*

# Копируем и устанавливаем зависимости
COPY requirements.txt .
RUN pip wheel --no-cache-dir --no-deps --wheel-dir /app/wheels -r requirements.txt

# Финальный образ
FROM python:3.11-slim

WORKDIR /app

# Создаем непривилегированного пользователя
RUN groupadd -r mluser && useradd -r -g mluser mluser

# Копируем wheels из builder stage
COPY --from=builder /app/wheels /wheels
COPY --from=builder /app/requirements.txt .

# Устанавливаем зависимости
RUN pip install --no-cache-dir /wheels/* \
    && rm -rf /wheels

# Копируем код приложения
COPY main.py .
COPY models/ ./models/

# Переменные окружения
ENV MODEL_VERSION=v1.0.0
ENV MODEL_PATH=/app/models/model.pkl
ENV PYTHONUNBUFFERED=1

# Меняем владельца файлов
RUN chown -R mluser:mluser /app

# Переключаемся на непривилегированного пользователя
USER mluser

# Expose порт
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8080/health')" || exit 1

# Запуск приложения
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8080"]
