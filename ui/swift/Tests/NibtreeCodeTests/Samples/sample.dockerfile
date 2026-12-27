# syntax=docker/dockerfile:1
  # The build. größe 日本
ARG VERSION=1.24
FROM node:22-alpine AS build
FROM --platform=linux/amd64 golang:${VERSION} as tools
from alpine
FROM alpine # not a comment
FROM scratch
LABEL maintainer="me@example.com" version='1.0' note="a \"quoted\" text"
ENV PATH=/app/bin:$PATH \
    NODE_ENV="production" \
    # a comment in between
    NAME='it is' EMPTY=""
WORKDIR /app
COPY --from=build --chown=node:node package.json bun.lock ./
ADD https://example.com/a.tar.gz /tmp/
RUN apt-get update && apt-get install -y \
    git \
    jq   # a mistake for the web
RUN echo "one $HOME" 'two' three
RUN ["npm", "run", "build \"all\""]
RUN `
    echo more
  run make
Shell ["/bin/bash", "-c"]
EXPOSE 80
EXPOSE 443/tcp 8080/udp
EXPOSE $PORT 90
USER node
VOLUME ["/data", "/logs"]
STOPSIGNAL SIGTERM
HEALTHCHECK --interval=30s CMD test -f /tmp/ready || exit 1
ONBUILD RUN echo 'it''s'
CMD
RUN   # nothing to run
MAINTAINER me
ENTRYPOINT ["node", "server.js"] # after
CMD [
  "node",
  "main.js"
]
RUNNER is not one
echo not one either
RUN "a string that never ends
RUN echo "over
two lines \
and more" done
FROM
RUN echo a as b
RUN x
FROM	tabs	AS	last
ENV broken="never ends \
