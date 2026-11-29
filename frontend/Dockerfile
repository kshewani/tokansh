# TokANSH Frontend — React + Vite + TypeScript SPA
#
# Multi-stage build:
#   1. node:24-alpine installs deps and runs `vite build` (VITE_* vars baked in)
#   2. nginx:alpine serves the static `dist/` folder
#
# Build args:
#   VITE_API_MODE       — real | preview (default: real)
#   VITE_API_BASE_URL   — API origin for Connected Mode (default: http://localhost)
#
# Build:
#   docker build -t tokansh-frontend ./frontend

# ---------------- Builder stage ----------------
FROM node:24-alpine AS builder

WORKDIR /app

# Dev dependencies are needed at build time (tsc, vite); do not set NODE_ENV=production here.

# Accept Vite env vars at build time (VITE_* prefix is required by Vite)
ARG VITE_API_MODE=preview
ARG VITE_API_BASE_URL=

ENV VITE_API_MODE=${VITE_API_MODE} \
    VITE_API_BASE_URL=${VITE_API_BASE_URL}

# Install dependencies
COPY package.json package-lock.json ./
RUN npm ci

# Copy source and build
COPY . .
RUN npm run build

# ---------------- Runner stage ----------------
FROM nginx:alpine

# Copy built static assets
COPY --from=builder /app/dist /usr/share/nginx/html

# Nginx config for the SPA (fallback to index.html for client-side routes)
COPY docker.default.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
