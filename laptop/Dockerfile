FROM docker:29.10.2-cli@sha256:cc8dfc3346c62e18fef4a763004e6a4a09edbe23c2796b5a531bc416fea27439 AS docker

FROM jenkins/inbound-agent:3398.v6017b_7079644-2-jdk21@sha256:2e9657263a6eec5c87f7230e039f4105fc2b61d93e80e2f300a74ca50f79d3a2

USER root
ENV HOME=/root
WORKDIR /root/helper

COPY --from=docker /usr/local/bin/docker /usr/local/bin/docker
COPY --chmod=755 laptop/connect laptop/start laptop/stop torch/ask-pin torch/start-torch-helper /usr/local/bin/
COPY --chmod=755 torch/on-torch/ /usr/local/lib/torch-helper/

ENTRYPOINT ["connect"]
