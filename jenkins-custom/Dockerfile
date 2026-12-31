FROM docker:29-cli AS docker-cli

FROM jenkins/jenkins:lts-jdk21

USER root

COPY --from=docker-cli /usr/local/bin/docker /usr/local/bin/docker

RUN usermod -aG 0 jenkins

USER jenkins
