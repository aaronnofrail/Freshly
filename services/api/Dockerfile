FROM golang:1.27-alpine AS build

WORKDIR /src
COPY services/api/go.mod services/api/go.sum ./
RUN go mod download
COPY services/api/ .
RUN CGO_ENABLED=0 GOOS=linux go build -o /out/freshly-api ./cmd/api

FROM alpine:3.20
RUN apk add --no-cache ca-certificates tzdata
WORKDIR /app
COPY --from=build /out/freshly-api /app/freshly-api
EXPOSE 8080
ENTRYPOINT ["/app/freshly-api"]
