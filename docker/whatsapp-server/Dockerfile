# Builds the Automata WhatsApp server (Evolution API fork with Baileys) from
# public source — no pre-published container registry required. The application
# expects this fork's API (LID mapping, health reports, hardening); stock
# evoapicloud/evolution-api is not a drop-in substitute.
#
# Build from the repository root:
#
#   docker build -f docker/whatsapp-server/Dockerfile -t automata-whatsapp-server:local .
#
# Pin the upstream release with WHATSAPP_SERVER_REF (git tag on the public repo).

ARG WHATSAPP_SERVER_REPO=https://github.com/Operational-Intelligence-Inc/automata-whatsapp-server.git
ARG WHATSAPP_SERVER_REF=v3.6.15

FROM node:24-alpine AS source
ARG WHATSAPP_SERVER_REPO
ARG WHATSAPP_SERVER_REF
RUN apk add --no-cache git
WORKDIR /src
RUN git clone --depth 1 --branch "${WHATSAPP_SERVER_REF}" "${WHATSAPP_SERVER_REPO}" evolution

FROM node:24-alpine AS builder
RUN apk update && \
    apk add --no-cache git ffmpeg wget curl bash openssl dos2unix
WORKDIR /evolution
COPY --from=source /src/evolution/ ./
RUN sed -i '/^AUTHENTICATION_API_KEY=/d' ./.env.example \
 && cp ./.env.example ./.env
RUN npm ci --silent
RUN chmod +x ./Docker/scripts/* && dos2unix ./Docker/scripts/*
RUN ./Docker/scripts/generate_database.sh
RUN npm run build

FROM node:24-alpine AS final
RUN apk update && \
    apk add --no-cache tzdata ffmpeg bash openssl
ENV TZ=UTC
ENV DOCKER_ENV=true
WORKDIR /evolution
COPY --from=builder /evolution/package.json ./package.json
COPY --from=builder /evolution/package-lock.json ./package-lock.json
COPY --from=builder /evolution/node_modules ./node_modules
COPY --from=builder /evolution/dist ./dist
COPY --from=builder /evolution/prisma ./prisma
COPY --from=builder /evolution/.env ./.env
COPY --from=builder /evolution/Docker ./Docker
COPY --from=builder /evolution/runWithProvider.js ./runWithProvider.js
COPY --from=builder /evolution/tsup.config.ts ./tsup.config.ts
EXPOSE 8080
ENTRYPOINT ["/bin/bash", "-c", ". ./Docker/scripts/deploy_database.sh && exec node --network-family-autoselection-attempt-timeout=1000 dist/main"]