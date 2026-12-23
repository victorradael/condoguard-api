# -- Build Stage --
FROM golang:1.27.5-alpine3.24@sha256:73ccbb50bd7aee45389a12248d61e76f144a841429551fd6208201b535b09868 AS builder

WORKDIR /src

# Copiar arquivos de dependência
COPY go.mod go.sum ./
RUN go mod download

# Copiar o restante do código
COPY . .

# Compilar os binários: servidor, migrações e criação do primeiro admin
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/condoguard-api ./cmd/server && \
    CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/condoguard-migrate ./cmd/migrate && \
    CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/condoguard-createadmin ./cmd/createadmin

# -- Final Stage --
FROM alpine:3.25@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e

# Certificados CA (TLS para PostgreSQL/Redis fora do host) e usuário sem privilégios
RUN apk --no-cache add ca-certificates && \
    addgroup -S -g 10001 condoguard && \
    adduser -S -D -H -u 10001 -G condoguard condoguard

COPY --from=builder /out/ /usr/local/bin/

USER 10001:10001

# Expor a porta configurada (default 8080)
EXPOSE 8080

HEALTHCHECK --interval=10s --timeout=3s --start-period=15s --retries=3 \
    CMD wget -q -O /dev/null "http://127.0.0.1:${PORT:-8080}/health" || exit 1

# O primeiro admin: docker compose exec api condoguard-createadmin
ENTRYPOINT ["condoguard-api"]
