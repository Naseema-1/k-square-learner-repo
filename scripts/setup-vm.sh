#!/usr/bin/env bash
# Installs everything the program needs on your Ubuntu VM (AWS EC2), in one go.
# Run it on the VM, from the course folder:  bash scripts/setup-vm.sh
# Safe to run again: it skips what is already installed.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
# No questions during installs, and wait (up to 10 minutes) if Ubuntu's own
# automatic updates are still running on a freshly started VM.
APT="sudo DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -o DPkg::Lock::Timeout=600"
VENV="$HOME/fde-venv"
ARCH=$(dpkg --print-architecture)            # amd64 or arm64
# The cluster machines are x86 (t3), and images are built on this VM, so the VM must be x86 too.
[ "$ARCH" = "amd64" ] || { echo "This VM is $ARCH. fde-vm must be an x86 (amd64) machine, for example t3.medium."; exit 1; }
AWSARCH=x86_64

step () { echo; echo "=== $1"; }

step "1/7  Basic tools (git, curl, unzip, tmux, Python, nano)"
$APT update -y
$APT install -y apt-transport-https ca-certificates gnupg curl git tmux unzip \
  python3 python3-venv python3-pip nano

step "2/7  AWS CLI (the aws command)"
if ! aws --version 2>/dev/null | grep -q "aws-cli/2"; then
  TMP=$(mktemp -d)
  curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-${AWSARCH}.zip" -o "$TMP/awscliv2.zip"
  unzip -q "$TMP/awscliv2.zip" -d "$TMP"
  sudo "$TMP/aws/install" --update
  rm -rf "$TMP"
fi

step "3/7  kubectl"
# Kubernetes' own package source.
K8S_MINOR=v1.34
curl -fsSL "https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/Release.key" \
  | sudo gpg --dearmor --yes -o /usr/share/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/ /" \
  | sudo tee /etc/apt/sources.list.d/kubernetes.list >/dev/null
$APT update -y
$APT install -y kubectl

step "4/7  Terraform (used from Day 2)"
# HashiCorp's own package source, so we get a current Terraform.
curl -fsSL https://apt.releases.hashicorp.com/gpg \
  | sudo gpg --dearmor --yes -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(. /etc/os-release && echo "$VERSION_CODENAME") main" \
  | sudo tee /etc/apt/sources.list.d/hashicorp.list >/dev/null
$APT update -y
$APT install -y terraform

# One shared folder for Terraform's plugins, so warmup/ and infra/ do not each
# download the 700 MB AWS plugin (the VM's disk is small).
mkdir -p "$HOME/.terraform.d/plugin-cache"
printf 'plugin_cache_dir = "$HOME/.terraform.d/plugin-cache"\nplugin_cache_may_break_dependency_lock_file = true\n' > "$HOME/.terraformrc"

step "5/7  Docker"
$APT install -y docker.io docker-buildx
sudo systemctl enable --now docker
# Lets you run docker without sudo. It takes effect after you reconnect.
sudo usermod -aG docker "$USER"

step "6/7  Python space for the helper scripts ($VENV)"
if [ ! -d "$VENV" ]; then
  python3 -m venv "$VENV"
fi
"$VENV/bin/pip" install --quiet --upgrade pip
"$VENV/bin/pip" install --quiet -r "$REPO_DIR/claims-app/requirements-dev.txt"

step "7/7  Open the Python space automatically in every new terminal"
if ! grep -q "fde-venv/bin/activate" "$HOME/.bashrc"; then
  echo 'source ~/fde-venv/bin/activate' >> "$HOME/.bashrc"
fi

echo
echo "Installed:"
aws --version
kubectl version --client 2>/dev/null | head -1
terraform version | head -1
docker --version
"$VENV/bin/python" --version
echo
echo "Done. Next: close this terminal and open a new one (so Docker works"
echo "without sudo), then continue with the next step of the setup guide."
