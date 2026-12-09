# 1) Precomprime los archivos pesados (brotli + gzip) una sola vez en el build
FROM alpine:3.20 AS pack
RUN apk add --no-cache brotli gzip
WORKDIR /site
COPY index.html icon.svg ./
COPY play/ ./play/
RUN find . -type f \( -name '*.wasm' -o -name '*.pck' -o -name '*.js' -o -name '*.html' -o -name '*.svg' \) \
    -exec brotli -q 11 -k {} \; -exec gzip -9 -k {} \;

# 2) Caddy sirve la versión precomprimida según lo que acepte el navegador
FROM caddy:2-alpine
COPY Caddyfile /etc/caddy/Caddyfile
COPY --from=pack /site /srv
EXPOSE 80
