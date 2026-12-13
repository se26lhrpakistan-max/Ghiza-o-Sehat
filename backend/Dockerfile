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
COPY model/food_classes_v3.json ./model/food_classes_v3.json
COPY model/model_metadata_v3.json ./model/model_metadata_v3.json

# Bake ConvNeXt-Tiny V3 weights into the container image and verify SHA-256 + startup load
ARG MODEL_V3_URL="https://ufosuaznlo0zx8z8.public.blob.vercel-storage.com/models/ghiza_convnext_tiny_v3.pth"
ARG MODEL_V3_SHA256="7b2a5924c2a52f086645128714a6005687c99aff8ffa73524a4097f5a1a22824"
RUN python -c "import hashlib, urllib.request; p='model/ghiza_convnext_tiny_v3.pth'; urllib.request.urlretrieve('${MODEL_V3_URL}', p); h=hashlib.sha256(open(p,'rb').read()).hexdigest(); assert h=='${MODEL_V3_SHA256}', f'SHA256 mismatch: {h}'; print('Verified V3 weights:', h)" \
    && python -c "from app.ml.model_loader import food_model; food_model.load(); assert food_model.version == 'v3' and len(food_model.classes) == 36; print('Loaded:', food_model.version, food_model.architecture, len(food_model.classes))"

EXPOSE 8000

# Single worker keeps only one copy of ConvNeXt-Tiny V3 in memory.
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000} --workers 1"]
