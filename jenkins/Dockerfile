# Jenkins LTS 2.580.2 (Java 21) + cliente Docker (CLI, Buildx y Compose) + JCasC + plugins
FROM jenkins/jenkins:2.580.2-jdk21

USER root

# Cliente Docker y plugins buildx + compose desde versión exacta fija
COPY --from=docker:29.10.0-cli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=docker:29.10.0-cli /usr/local/libexec/docker/cli-plugins/docker-buildx /usr/local/libexec/docker/cli-plugins/docker-buildx
COPY --from=docker:29.10.0-cli /usr/local/libexec/docker/cli-plugins/docker-compose /usr/local/libexec/docker/cli-plugins/docker-compose

# JCasC fuera de /ref/ para que cada reconstrucción aplique siempre jenkins.yaml
COPY --chown=jenkins:jenkins jenkins.yaml /usr/share/jenkins/casc/jenkins.yaml

USER jenkins

COPY plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt

RUN git config --global --add safe.directory '*'

ENV CASC_JENKINS_CONFIG=/usr/share/jenkins/casc/jenkins.yaml
