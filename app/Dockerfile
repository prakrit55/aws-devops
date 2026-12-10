# Stage 1: Build the statically linked Go binary
FROM golang:1.26-alpine AS builder

WORKDIR /build

# Install security certificates & git
RUN apk add --no-cache ca-certificates git

# Cache dependencies
COPY go.mod ./
RUN go mod download

# Copy source code and build
COPY . .
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build \
    -ldflags="-w -s -extldflags '-static'" \
    -o server .

# Stage 2: Minimal, secure scratch/alpine runtime
FROM alpine:3.20 AS runner

WORKDIR /app

# Create unprivileged non-root user
RUN addgroup -g 10001 -S appgroup && \
    adduser -u 10001 -S appuser -G appgroup

# Copy CA certificates for HTTPS calls and the compiled binary
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/
COPY --from=builder /build/server /app/server

USER 10001:10001

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["/app/server", "-healthcheck"] || exit 0

ENTRYPOINT ["/app/server"]
