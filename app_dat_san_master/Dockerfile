# Stage 1: Build Flutter Web release bundle
FROM ghcr.io/cirruslabs/flutter:3.29.3 AS builder
WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
RUN flutter build web --release \
    --dart-define=API_HOST=same-origin \
    --dart-define=AI_HOST=same-origin \
    --dart-define=GOOGLE_MAPS_API_KEY=

# Stage 2: Nginx reverse proxy + static Web hosting
FROM nginx:1.27-alpine AS runtime
RUN apk add --no-cache curl

COPY --from=builder /app/build/web /usr/share/nginx/html
COPY nginx.conf.template /etc/nginx/templates/default.conf.template

ENV BE_HOST=13.236.195.44 \
    BE_PORT=8080 \
    AI_PORT=8001

EXPOSE 80

HEALTHCHECK --interval=20s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -fsS http://127.0.0.1:80/ > /dev/null || exit 1
