# TokANSH Gateway — Go private DRUNIX gateway
#
# Multi-stage build:
#   1. golang:1.24-alpine compiles the gateway binary (module cache pre-fetched)
#   2. gcr.io/distroless/static-debian12 runs the binary (no shell, minimal attack surface)
#
# Configuration is supplied entirely via environment variables (no .env auto-loading).
# DRUNIX certificate/key paths are volume-mounted at runtime; never embedded in the image.
#
# Build:
#   docker build -t tokansh-gateway ./gateway

# ---------------- Builder stage ----------------
FROM golang:1.24-alpine AS builder

WORKDIR /src

ENV CGO_ENABLED=0 \
    GOFLAGS=-mod=readonly

# Download dependencies first (better layer caching)
COPY go.mod go.sum ./
RUN go mod download

# Copy source and build the gateway binary
COPY . .
RUN go build -o /bin/gateway ./cmd/gateway

# ---------------- Runner stage ----------------
FROM gcr.io/distroless/static-debian12:nonroot

USER nonroot:nonroot

COPY --from=builder /bin/gateway /bin/gateway

EXPOSE 8001

ENTRYPOINT ["/bin/gateway"]
