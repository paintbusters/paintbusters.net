# Stage 1: build the site with a pinned Hugo version
FROM ghcr.io/gohugoio/hugo:v0.171.0 AS build
WORKDIR /src
COPY . .
RUN hugo --minify --destination /public

# Stage 2: serve the static output
FROM nginx:alpine
COPY nginx/default.conf /etc/nginx/conf.d/default.conf
COPY --from=build /public /usr/share/nginx/html
EXPOSE 80
