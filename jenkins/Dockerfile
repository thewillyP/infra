FROM jenkins/jenkins:2.580.3-lts-jdk21@sha256:161ec15b027ea80911256552191034bf2aaede1aa39dd06ca1fef60d9b585be5

USER root

ENV JAVA_OPTS="-Djenkins.install.runSetupWizard=false"
ENV CASC_JENKINS_CONFIG=/usr/local/jenkins/casc.yaml

COPY jenkins/plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt

COPY jenkins/casc.yaml jenkins/jobs.groovy places/torch/torch-helper.groovy /usr/local/jenkins/
COPY --chmod=755 places/torch/connect-torch /usr/local/jenkins/
COPY --chmod=755 places/torch/ /usr/local/lib/places/torch/
COPY --chmod=755 things/ /usr/local/lib/things/
