"""
Скрипт для обучения и сохранения ML модели.
Создает простую модель для демонстрации.
"""

import pickle
import numpy as np
from sklearn.linear_model import LinearRegression
from sklearn.ensemble import RandomForestRegressor
from sklearn.datasets import make_regression
import os

def train_and_save_model(model_path: str = "models/model.pkl", model_type: str = "linear"):
    """
    Обучает модель на синтетических данных и сохраняет её.
    
    Args:
        model_path: Путь для сохранения модели
        model_type: Тип модели ('linear' или 'rf')
    """
    # Создаем синтетические данные
    print("Generating synthetic data...")
    X, y = make_regression(
        n_samples=1000,
        n_features=3,
        noise=0.1,
        random_state=42
    )
    
    # Выбираем модель
    if model_type == "linear":
        model = LinearRegression()
        print("Training Linear Regression model...")
    else:
        model = RandomForestRegressor(n_estimators=10, random_state=42)
        print("Training Random Forest model...")
    
    # Обучаем модель
    model.fit(X, y)
    
    # Оцениваем качество
    score = model.score(X, y)
    print(f"Model R² score: {score:.4f}")
    
    # Создаем директорию если не существует
    os.makedirs(os.path.dirname(model_path), exist_ok=True)
    
    # Сохраняем модель
    with open(model_path, "wb") as f:
        pickle.dump(model, f)
    
    print(f"Model saved to {model_path}")
    
    # Тестовое предсказание
    test_input = np.array([[1.0, 2.0, 3.0]])
    prediction = model.predict(test_input)
    print(f"Test prediction for {test_input[0]}: {prediction[0]:.4f}")
    
    return model


if __name__ == "__main__":
    import argparse
    
    parser = argparse.ArgumentParser(description="Train and save ML model")
    parser.add_argument(
        "--model-type", 
        choices=["linear", "rf"], 
        default="linear",
        help="Type of model to train"
    )
    parser.add_argument(
        "--output", 
        default="models/model.pkl",
        help="Output path for the model"
    )
    
    args = parser.parse_args()
    
    train_and_save_model(args.output, args.model_type)
