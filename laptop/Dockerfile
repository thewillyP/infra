FROM docker:29.10.2-cli@sha256:cc8dfc3346c62e18fef4a763004e6a4a09edbe23c2796b5a531bc416fea27439 AS docker
FROM ghcr.io/opentofu/opentofu:1.13.13-minimal@sha256:2cacb6e552b6f985af5bd6f8b47f7ac23c4454c04c1d738f87f2477b7d9ee7dd AS tofu
FROM amazon/aws-cli:2.44.8@sha256:907b541299a1205cec6fb80ac7c4aec3c7bff7159b1cf5e2241a03fe253e60a1 AS aws

FROM jenkins/inbound-agent:3398.v6017b_7079644-2-jdk21@sha256:2e9657263a6eec5c87f7230e039f4105fc2b61d93e80e2f300a74ca50f79d3a2

USER root
ENV HOME=/root
WORKDIR /root/helper

RUN apt-get update && apt-get install --yes --no-install-recommends zstd && rm -r /var/lib/apt/lists/*
COPY --from=docker /usr/local/bin/docker /usr/local/bin/docker
COPY --from=docker /usr/local/libexec/docker/cli-plugins/docker-compose /usr/local/libexec/docker/cli-plugins/docker-compose
COPY --from=tofu /usr/local/bin/tofu /usr/local/bin/tofu
COPY --from=aws /usr/local/aws-cli /usr/local/aws-cli
RUN ln -s /usr/local/aws-cli/v2/current/bin/aws /usr/local/bin/aws

ENV TF_PLUGIN_CACHE_DIR=/usr/local/lib/tofu-plugins
COPY clearml-server/accounts/versions.tf clearml-server/accounts/.terraform.lock.hcl /tmp/plugins/
RUN mkdir "$TF_PLUGIN_CACHE_DIR" && tofu -chdir=/tmp/plugins init -backend=false -input=false && rm -r /tmp/plugins

COPY --chmod=755 laptop/connect laptop/start laptop/stop laptop/start-from-copy laptop/stop-to-copy /usr/local/bin/
COPY --chmod=755 torch/ask-pin torch/start-torch-helper torch/send-keys /usr/local/bin/
COPY --chmod=755 torch/on-torch/ /usr/local/lib/torch-helper/
COPY --chmod=755 clearml-slurm-autoscaler/ /usr/local/lib/torch-helper/clearml-slurm-autoscaler/
COPY aws/ /usr/local/lib/aws/
COPY clearml-server/ /usr/local/lib/things/clearml-server/

ENTRYPOINT ["connect"]
