# ML Deployment Project

Проект демонстрирует развертывание ML-сервиса с использованием Docker, Blue-Green стратегии и CI/CD через GitHub Actions.

## 📁 Структура проекта

```
ml-deployment-project/
├── main.py                      # FastAPI приложение
├── train_model.py               # Скрипт обучения модели
├── requirements.txt             # Python зависимости
├── Dockerfile                   # Docker образ
├── docker-compose.yml           # Основной compose с nginx
├── docker-compose.blue.yml      # Blue окружение
├── docker-compose.green.yml     # Green окружение
├── models/
│   └── model.pkl               # Обученная модель
├── nginx/
│   ├── nginx.conf              # Базовая конфигурация
│   ├── nginx.blue.conf         # Конфиг для Blue
│   └── nginx.green.conf        # Конфиг для Green
├── scripts/
│   ├── switch.sh               # Переключение трафика
│   └── deploy.sh               # Автоматический деплой
├── tests/
│   └── test_api.py             # Тесты API
└── .github/
    └── workflows/
        └── deploy.yml          # GitHub Actions CI/CD
```

## 🚀 Быстрый старт

### 1. Подготовка

```bash
cd ml-deployment-project

# Сделать скрипты исполняемыми
chmod +x scripts/*.sh

# Обучить модель
pip install -r requirements.txt
python train_model.py
```

### 2. Локальный запуск (без Docker)

```bash
# Запуск сервера
uvicorn main:app --host 0.0.0.0 --port 8080 --reload

# Проверка
curl http://localhost:8080/health
curl -X POST http://localhost:8080/predict -H "Content-Type: application/json" -d '{"x": [[1,2,3]]}'
```

### 3. Запуск в Docker

```bash
# Собрать и запустить один контейнер
docker build -t ml-service:v1.0.0 .
docker run -p 8080:8080 -e MODEL_VERSION=v1.0.0 ml-service:v1.0.0

# Проверка
curl http://localhost:8080/health
```

### 4. Blue-Green Deployment

```bash
# Запустить всю инфраструктуру (nginx + blue + green)
docker compose up -d

# Проверить статус
./scripts/switch.sh status

# Переключить на Green
./scripts/switch.sh green

# Откатиться на Blue
./scripts/switch.sh blue
```

## 📡 API Endpoints

| Endpoint | Method | Описание |
|----------|--------|----------|
| `/` | GET | Информация о сервисе |
| `/health` | GET | Health check с версией модели |
| `/predict` | POST | Инференс модели |
| `/metrics` | GET | Метрики для мониторинга |
| `/docs` | GET | Swagger UI документация |

### Примеры запросов

```bash
# Health check
curl http://localhost/health
# {"status":"ok","version":"v1.0.0","model_loaded":true}

# Предсказание
curl -X POST http://localhost/predict \
  -H "Content-Type: application/json" \
  -d '{"x": [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0]]}'
# {"predictions":[6.0, 15.0],"model_version":"v1.0.0"}
```

## 🔄 Blue-Green Deployment

### Архитектура

```
                    ┌─────────────┐
    Клиент ────────►│   Nginx     │
                    │   (LB)      │
                    └──────┬──────┘
                           │
              ┌────────────┴────────────┐
              │                         │
              ▼                         ▼
    ┌─────────────────┐       ┌─────────────────┐
    │  Blue (v1.0.0)  │       │ Green (v1.1.0)  │
    │    :8081        │       │    :8082        │
    └─────────────────┘       └─────────────────┘
```

### Процесс деплоя

1. **Текущее состояние**: Blue активен, обслуживает трафик
2. **Деплой новой версии**: Green обновляется
3. **Health check**: Проверяем Green работоспособен
4. **Переключение**: Nginx перенаправляет трафик на Green
5. **Откат (при ошибке)**: Nginx возвращает трафик на Blue

### Команды

```bash
# Деплой новой версии
./scripts/deploy.sh v1.1.0

# Ручное переключение
./scripts/switch.sh green  # На Green
./scripts/switch.sh blue   # На Blue
./scripts/switch.sh status # Статус
./scripts/switch.sh rollback # Откат
```

## 🔧 CI/CD (GitHub Actions)

### Workflow

```yaml
push to main
    │
    ▼
┌─────────┐    ┌─────────┐    ┌─────────┐    ┌──────────────┐
│  Test   │───►│  Build  │───►│ Deploy  │───►│ Health Check │
└─────────┘    └─────────┘    └─────────┘    └──────────────┘
```

### Настройка секретов в GitHub

| Секрет | Описание |
|--------|----------|
| `GITHUB_TOKEN` | Автоматически предоставляется GitHub |
| `CLOUD_TOKEN` | Токен для деплоя в облако |
| `CLOUD_DEPLOY_URL` | URL API для деплоя |
| `APP_URL` | URL развернутого приложения |
| `DEPLOY_HOST` | SSH хост для деплоя |
| `DEPLOY_USER` | SSH пользователь |
| `DEPLOY_SSH_KEY` | SSH приватный ключ |

### Ручной запуск

```bash
# Через GitHub UI: Actions → ML Model Deployment → Run workflow
# Или через gh CLI:
gh workflow run deploy.yml -f model_version=v1.2.0
```

## 🧪 Тестирование

```bash
# Установка зависимостей
pip install -r requirements.txt

# Обучение модели (необходимо для тестов)
python train_model.py

# Запуск тестов
pytest tests/ -v

# Запуск с coverage
pytest tests/ -v --cov=main --cov-report=term-missing
```

## 📊 Переменные окружения

| Переменная | Описание | По умолчанию |
|------------|----------|--------------|
| `MODEL_VERSION` | Версия модели | `v1.0.0` |
| `MODEL_PATH` | Путь к файлу модели | `models/model.pkl` |

## 🛠 Разработка

### Добавление новой версии модели

1. Обновите модель в `train_model.py`
2. Обучите новую модель: `python train_model.py`
3. Обновите `MODEL_VERSION` в Dockerfile или передайте через переменную
4. Соберите новый образ: `docker build -t ml-service:v1.1.0 .`
5. Задеплойте: `./scripts/deploy.sh v1.1.0`

### Структура запроса /predict

```json
{
  "x": [
    [feature1, feature2, feature3],
    [feature1, feature2, feature3]
  ]
}
```

### Структура ответа /predict

```json
{
  "predictions": [value1, value2],
  "model_version": "v1.0.0"
}
```
