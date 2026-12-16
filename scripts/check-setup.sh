#!/usr/bin/env bash
# Checks that your AWS workspace (the VM) is ready.
# Run it on your VM, from the course folder: bash scripts/check-setup.sh
ok=0

check () {
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then
    echo "  OK       $name"
  else
    echo "  MISSING  $name"
    ok=1
  fi
}

echo "Checking your setup..."
ARN=$(aws sts get-caller-identity --query Arn --output text 2>/dev/null)
REGION=$(aws configure get region 2>/dev/null)

check "Signed in to AWS (${ARN:-nobody})"           test -n "$ARN"
check "Default region is Mumbai (${REGION:-none})"  test "$REGION" = "ap-south-1"
check "kubectl is installed"                        kubectl version --client
check "Docker works without sudo"                   docker info
check "Terraform is installed"                      terraform version
check "tmux is installed"                           tmux -V
check "Python package httpx"                        python3 -c "import httpx"
check "VM is x86 (amd64)"                           test "$(dpkg --print-architecture)" = "amd64"
check "At least 4 GB free on the disk"              sh -c '[ "$(df --output=avail -BG / | tail -1 | tr -dc 0-9)" -ge 4 ]'
check "Terraform plugin cache is set up"            test -f "$HOME/.terraformrc"

echo
if [ $ok -eq 0 ]; then
  echo "All good. Your setup is ready."
else
  echo "Something is missing. See the setup guide, section 'If a check fails'."
fi
exit $ok
