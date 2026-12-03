FROM python:3.13-alpine AS builder
COPY --from=ghcr.io/astral-sh/uv:0.13.12 /uv /uvx /bin/

WORKDIR /app

ENV UV_COMPILE_BYTECODE=1
ENV UV_LINK_MODE=copy

COPY pyproject.toml \
     uv.lock \
   .
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync \
        --locked \
        --no-dev

#---
FROM python:3.13-alpine AS base

RUN apk add --no-cache openjdk17-jre-headless

COPY --from=builder /app/.venv /app/.venv

WORKDIR /app
COPY ./app .

ENV PATH="/app/.venv/bin:$PATH"
CMD ["gunicorn", "--bind", "0.0.0.0:80", "--workers", "5", "--timeout", "600", "--max-requests", "1", "--max-requests-jitter", "3", "main:app()"]

#---
FROM base AS snapshot

COPY --from=ghcr.io/astral-sh/uv:0.13.12 /uv /bin/

RUN --mount=type=bind,from=pyxform,target=/tmp/pyxform \
    uv pip install \
        --python /app/.venv/bin/python \
        --requirements /tmp/pyxform/pylock.toml \
    && uv pip install \
        --python /app/.venv/bin/python \
        --reinstall-package pyxform \
        /tmp/pyxform

RUN /app/.venv/bin/python -c "import importlib.metadata, pyxform.xls2xform; print(importlib.metadata.version('pyxform'))"

FROM base AS runtime
