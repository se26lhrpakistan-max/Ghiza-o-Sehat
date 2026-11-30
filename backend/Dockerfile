FROM python:3.11-slim

LABEL org.opencontainers.image.source="https://github.com/se26lhrpakistan-max/Ghiza-o-Sehat"

WORKDIR /app

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PORT=8000

COPY requirements.txt .
RUN pip install --no-cache-dir --upgrade pip \
    && pip install --no-cache-dir -r requirements.txt

COPY app ./app
COPY model/ghiza_efficientnet_b0_v2.pth ./model/ghiza_efficientnet_b0_v2.pth
COPY model/food_classes_v2.json ./model/food_classes_v2.json
COPY model/model_metadata_v2.json ./model/model_metadata_v2.json

EXPOSE 8000

# Single worker keeps only one copy of EfficientNet-B0 in memory.
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000} --workers 1"]
