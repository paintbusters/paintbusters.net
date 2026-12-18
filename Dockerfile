ARG BASE_DIGEST=""
FROM nginx:stable${BASE_DIGEST:+@${BASE_DIGEST}}
ARG BASE_DIGEST=""
LABEL org.opencontainers.image.base.name="nginx:stable" \
      org.opencontainers.image.base.digest="${BASE_DIGEST}"
COPY nginx/default.conf /etc/nginx/conf.d/default.conf
COPY public /usr/share/nginx/html
