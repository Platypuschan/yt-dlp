# yt-dlp-webui (marcopiovanello) mit stets aktuellem yt-dlp und Deno
ARG WEBUI_REF=master

FROM node:24-slim AS src
ARG WEBUI_REF
RUN apt-get update && apt-get install -y --no-install-recommends git ca-certificates && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch "${WEBUI_REF}" https://github.com/marcopiovanello/yt-dlp-web-ui /usr/src/yt-dlp-webui

COPY patches/metadata_cookies.go /usr/src/yt-dlp-webui/server/internal/metadata/cookies_patch.go
RUN sed -i 's|exec.Command(config.Instance().Paths.DownloaderPath, url, "-J")|exec.Command(config.Instance().Paths.DownloaderPath, metadataArgs(url)...)|' /usr/src/yt-dlp-webui/server/internal/metadata/fetchers.go \
 && grep -q 'metadataArgs(url)' /usr/src/yt-dlp-webui/server/internal/metadata/fetchers.go
# Upstream-Sanitizer lehnt das vom Frontend gesendete "--cookies=cookies.txt" ab; Start() scheitert dann still (Download bleibt "pending")
RUN sed -i 's|^var allowedFlags = map\[string\]bool{|&\n\t"--cookies=cookies.txt": true,|' /usr/src/yt-dlp-webui/server/internal/downloaders/utils.go \
 && grep -q '"--cookies=cookies.txt": true' /usr/src/yt-dlp-webui/server/internal/downloaders/utils.go

FROM node:24-slim AS ui
ENV PNPM_HOME="/pnpm"
ENV PATH="$PNPM_HOME:$PATH"
COPY --from=src /usr/src/yt-dlp-webui /usr/src/yt-dlp-webui
WORKDIR /usr/src/yt-dlp-webui/frontend
RUN corepack enable && corepack prepare pnpm@11.4.0 --activate
RUN rm -rf node_modules && pnpm install && pnpm build

FROM golang AS build
WORKDIR /usr/src/yt-dlp-webui
COPY --from=src /usr/src/yt-dlp-webui .
COPY --from=ui /usr/src/yt-dlp-webui/frontend ./frontend
RUN CGO_ENABLED=0 GOOS=linux go build -o yt-dlp-webui

FROM python:alpine
RUN apk add --no-cache ffmpeg ca-certificates curl wget gnutls deno && \
    pip install --no-cache-dir -U "yt-dlp[default,curl-cffi,mutagen,pycryptodomex,phantomjs,secretstorage]"
VOLUME /downloads /config
WORKDIR /app
COPY --from=build /usr/src/yt-dlp-webui/yt-dlp-webui /app
ENV APP_PATHS_DOWNLOAD_PATH="/downloads"
ENV APP_PATHS_LOCAL_DATABASE_PATH="/config"
ENV APP_PATHS_JS_RUNTIME_PATH="deno:/usr/bin/deno"
EXPOSE 3033
ENTRYPOINT [ "./yt-dlp-webui", "--conf", "/config/config.yml" ]
