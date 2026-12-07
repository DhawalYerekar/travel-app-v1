#!/bin/bash
# Jenkins controller bootstrap: Java 21, Jenkins, Docker,
# AWS CLI, kubectl, Helm and Terraform.

set -Eeuo pipefail
export DEBIAN_FRONTEND=noninteractive

# Log all bootstrap output
exec > >(tee -a /var/log/jenkins-bootstrap.log) 2>&1

trap 'rc=$?; echo "ERROR: Bootstrap failed at line $LINENO (exit code $rc)"' ERR

echo "Starting Jenkins EC2 bootstrap..."

# ---- Clean up any old Jenkins repository configuration ----
rm -f /etc/apt/sources.list.d/jenkins.list

# ---- Base packages ----
apt-get update -y

apt-get install -y \
  ca-certificates \
  curl \
  gnupg \
  unzip \
  git \
  jq \
  fontconfig \
  openjdk-21-jre \
  docker.io \
  software-properties-common \
  wget

# ---- Ensure Java 21 is active ----
JAVA21_BIN="$(update-alternatives --list java | grep -E '/java-21-openjdk-.*/bin/java$' | head -n 1)"

if [ -z "$JAVA21_BIN" ]; then
  echo "ERROR: Java 21 executable not found"
  exit 1
fi

update-alternatives --set java "$JAVA21_BIN"
java -version

# ---- Docker ----
systemctl enable --now docker

# ---- Jenkins LTS repository ----
install -d -m 0755 /etc/apt/keyrings

curl -fsSL \
  https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key \
  -o /etc/apt/keyrings/jenkins-keyring.asc

chmod 644 /etc/apt/keyrings/jenkins-keyring.asc

echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
  > /etc/apt/sources.list.d/jenkins.list

apt-get update -y
apt-get install -y jenkins

# ---- Jenkins Docker permissions ----
usermod -aG docker jenkins

# ---- AWS CLI v2 ----
curl -fsSL \
  https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip \
  -o /tmp/awscliv2.zip

unzip -q /tmp/awscliv2.zip -d /tmp

if command -v aws >/dev/null 2>&1; then
  /tmp/aws/install --update
else
  /tmp/aws/install
fi

# ---- kubectl ----
KUBECTL_VERSION="v1.30.4"

curl -fsSL \
  -o /tmp/kubectl \
  "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl"

chmod 0755 /tmp/kubectl
install -m 0755 /tmp/kubectl /usr/local/bin/kubectl

# ---- Helm 3 ----
curl -fsSL \
  https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 \
  -o /tmp/get-helm-3

bash /tmp/get-helm-3

# ---- Terraform (HashiCorp repository) ----
curl -fsSL https://apt.releases.hashicorp.com/gpg \
  | gpg --dearmor --yes -o /usr/share/keyrings/hashicorp.gpg

chmod 644 /usr/share/keyrings/hashicorp.gpg

echo "deb [signed-by=/usr/share/keyrings/hashicorp.gpg] https://apt.releases.hashicorp.com $(. /etc/os-release && echo "$VERSION_CODENAME") main" \
  > /etc/apt/sources.list.d/hashicorp.list

apt-get update -y
apt-get install -y terraform

# ---- Start services ----
systemctl enable --now docker
systemctl enable jenkins
systemctl restart jenkins

# ---- Final validation ----
echo "========== INSTALLED VERSIONS =========="

java -version
docker --version
aws --version
kubectl version --client
helm version
terraform version

echo "========== SERVICE STATUS =========="

systemctl is-active docker
systemctl is-active jenkins

echo "Jenkins EC2 bootstrap completed successfully."
