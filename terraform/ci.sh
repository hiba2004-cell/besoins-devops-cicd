#!/bin/bash
set -eux
apt-get update
apt-get install -y docker.io fontconfig openjdk-21-jre-headless git unzip curl
mkdir -p /etc/apt/keyrings
curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key -o /etc/apt/keyrings/jenkins.asc
echo "deb [signed-by=/etc/apt/keyrings/jenkins.asc] https://pkg.jenkins.io/debian-stable binary/" > /etc/apt/sources.list.d/jenkins.list
apt-get update && apt-get install -y jenkins
usermod -aG docker jenkins && systemctl restart jenkins
curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/aws.zip
unzip -q /tmp/aws.zip -d /tmp && /tmp/aws/install
curl -fsSLo /usr/local/bin/kubectl "https://dl.k8s.io/release/$(curl -fsSL https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x /usr/local/bin/kubectl
echo vm.max_map_count=524288 > /etc/sysctl.d/99-sonar.conf && sysctl --system
docker run -d --name sonarqube --restart unless-stopped -p 9000:9000 \
  -v sonar_data:/opt/sonarqube/data -v sonar_ext:/opt/sonarqube/extensions sonarqube:community
