# ==============================================================================
# Stage 1: Builder (Download/compile Python wheels)
# ==============================================================================
FROM python:3.12-slim AS builder

WORKDIR /build

# Install build dependencies required only if a wheel needs compiling
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc \
    libffi-dev \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .

# Build all wheels into /wheels (including cryptography for MySQL 8.0 auth)
RUN pip wheel --no-cache-dir --wheel-dir /wheels -r requirements.txt

# ==============================================================================
# Stage 2: Runtime (Minimal, non-root production image)
# ==============================================================================
FROM python:3.12-slim

# Prevent Python from writing .pyc files and enable unbuffered logs
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# Create a dedicated non-root user and group (least-privilege security)
RUN groupadd -r stggroup && useradd -r -g stggroup stguser

WORKDIR /app

# Copy pre-built wheels from Stage 1 and install offline
COPY --from=builder /wheels /wheels
COPY requirements.txt .
RUN pip install --no-cache-dir --no-index --find-links=/wheels -r requirements.txt \
    && rm -rf /wheels

# Copy application code and templates
COPY app.py .
COPY templates ./templates

# Set ownership so stguser can run the app safely
RUN chown -R stguser:stggroup /app

USER stguser

EXPOSE 5000

# Run with Gunicorn WSGI server (2 sync workers)
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "2", "--access-logfile", "-", "app:app"]
