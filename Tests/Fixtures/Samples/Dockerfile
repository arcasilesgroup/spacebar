# A small Dockerfile, enough of the language to colour.
FROM swift:6.2-jammy AS builder

ARG CONFIGURATION=release
WORKDIR /src

COPY Package.swift Package.resolved ./
COPY Sources ./Sources
RUN swift build -c "$CONFIGURATION" --static-swift-stdlib

FROM ubuntu:24.04
LABEL org.opencontainers.image.title="spacebar"
ENV LANG=C.UTF-8
COPY --from=builder /src/.build/release/spacebar /usr/local/bin/spacebar
EXPOSE 8080
HEALTHCHECK --interval=30s CMD ["spacebar", "--health"]
ENTRYPOINT ["spacebar"]
CMD ["serve", "--port", "8080"]
