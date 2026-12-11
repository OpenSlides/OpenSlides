# Builds a deploy image containing the Kubernetes manifests and kubectl.
# Run it with access to a cluster to apply the whole OpenSlides setup:
#   docker run --rm -v "$HOME/.kube:/root/.kube" <image> -f /manifests
FROM alpine:3.21

ARG KUBECTL_VERSION=v1.32.3

RUN apk add --no-cache curl ca-certificates && \
    curl -fsSL "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl" \
      -o /usr/local/bin/kubectl && \
    chmod +x /usr/local/bin/kubectl && \
    apk del curl

WORKDIR /manifests
COPY dev/kubernetes/ /manifests/

ENTRYPOINT ["kubectl"]
CMD ["apply", "-f", "/manifests"]
