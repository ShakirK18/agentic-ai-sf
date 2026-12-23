# AgentCore Runtime runs ARM64 images. An x86 image uploads fine and then fails to start,
# so build with: docker buildx build --platform linux/arm64
#
# No HEALTHCHECK: Runtime ignores it and calls /ping instead, which the SDK answers.
#checkov:skip=CKV_DOCKER_2:Runtime ignores HEALTHCHECK and calls /ping instead
#
# Pinned by digest, so the same Dockerfile always gives the same base image.
FROM public.ecr.aws/docker/library/python:3.13-slim@sha256:608ead88b4be5e5f73e861b3fc7cc07076c9565a907051140a252e4d7be36534

WORKDIR /srv

RUN pip install --no-cache-dir uv==0.12.18

# Dependencies first. They change rarely, so later builds reuse this layer.
COPY pyproject.toml uv.lock ./
# --frozen installs exactly what uv.lock says, or fails.
RUN uv sync --frozen --no-dev --no-cache

COPY app ./app

# A normal user, so a break-in doesn't get root inside the container.
RUN useradd --uid 10001 --no-create-home agent
USER agent

ENV PATH="/srv/.venv/bin:$PATH" PYTHONUNBUFFERED=1

# Runtime sends requests to this port.
EXPOSE 8080

# opentelemetry-instrument turns tracing on without any change to the code.
CMD ["opentelemetry-instrument", "python", "-m", "app.main"]
