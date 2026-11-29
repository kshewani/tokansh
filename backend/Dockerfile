# TokANSH Backend — FastAPI modular monolith
#
# Build:
#   docker build -t tokansh-backend ./backend
#
# Runtime config is supplied via docker-compose environment (env_file + environment).
# Certificates/secrets are never embedded in this image.

FROM python:3.11-slim

WORKDIR /app

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

# System dependencies (minimal; no compiler needed for pinned wheels)
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Python dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir --upgrade pip \
    && pip install --no-cache-dir -r requirements.txt

# Application code
COPY app ./app
COPY alembic.ini .
COPY migrations ./migrations

# Persistent SQLite data directory
VOLUME ["/data"]

EXPOSE 8000

# Run Alembic migrations, then start the FastAPI application via uvicorn factory.
CMD ["sh", "-c", "python -m alembic upgrade head && python -m app"]
