#!/usr/bin/env bash
# Gets your VM ready for Day 3 (Terraform), then checks everything.
# Run it on your VM:  bash ~/day3/scripts/day-03-ready.sh
# Safe to run again: it skips what is already done. It builds nothing in AWS.
set -uo pipefail

REGION=ap-south-1
bad=0
say ()  { echo; echo "=== $1"; }
good () { echo "  OK     $1"; }
fix ()  { echo "  FIX    $1"; bad=1; }

say "1/5  Tools (Terraform, AWS command, nano)"
if command -v apt-get >/dev/null; then          # Ubuntu
  APT="sudo DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -o DPkg::Lock::Timeout=600"
  if ! command -v terraform >/dev/null; then
    $APT update -q && $APT install -y -q curl gnupg unzip nano
    curl -fsSL https://apt.releases.hashicorp.com/gpg \
      | sudo gpg --dearmor --yes -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
    echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(. /etc/os-release && echo "$VERSION_CODENAME") main" \
      | sudo tee /etc/apt/sources.list.d/hashicorp.list >/dev/null
    $APT update -q && $APT install -y -q terraform
  fi
  if ! command -v aws >/dev/null; then
    TMP=$(mktemp -d)
    curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m).zip" -o "$TMP/aws.zip"
    unzip -q "$TMP/aws.zip" -d "$TMP" && sudo "$TMP/aws/install"
    rm -rf "$TMP"
  fi
elif command -v dnf >/dev/null; then            # Amazon Linux (has the aws command already)
  if ! command -v terraform >/dev/null; then
    sudo dnf install -y -q dnf-plugins-core nano
    sudo dnf config-manager --add-repo https://rpm.releases.hashicorp.com/AmazonLinux/hashicorp.repo
    sudo dnf install -y -q terraform
  fi
fi
command -v terraform >/dev/null && good "$(terraform version | head -1)" || fix "Terraform is not installed. Run this script again."
command -v aws >/dev/null && good "aws command is installed" || fix "The aws command is not installed. Run this script again."

say "2/5  Room to work (memory and disk)"
# One shared plugin folder, so the big AWS plugin is downloaded only once.
mkdir -p "$HOME/.terraform.d/plugin-cache"
printf 'plugin_cache_dir = "$HOME/.terraform.d/plugin-cache"\nplugin_cache_may_break_dependency_lock_file = true\n' > "$HOME/.terraformrc"
# The AWS plugin and the extra memory need space. The VM's disk is only 8 GB.
NEED=500                                         # in MB
[ -z "$(ls -A "$HOME/.terraform.d/plugin-cache" 2>/dev/null)" ] && NEED=$((NEED + 1600))
[ -f /swapfile ] || NEED=$((NEED + 1024))
FREE=$(df --output=avail -BM / | tail -1 | tr -dc 0-9)
if [ "$FREE" -ge "$NEED" ]; then good "$FREE MB free on the disk"
else fix "Only $FREE MB free on the disk, $NEED MB needed. Run: docker system prune -af    then this script again."; fi

# A t3.micro has 1 GB of memory, and Terraform's AWS plugin needs about that
# much. A swap file lets Linux use some disk as extra memory.
MEM=$(free -m | awk '/^Mem:/{print $2}')
SWAP=$(free -m | awk '/^Swap:/{print $2}')
if [ "$((MEM + SWAP))" -ge 1700 ]; then
  good "Enough memory"
elif [ "$FREE" -lt "$NEED" ]; then
  fix "Extra memory not added yet: free some disk space first."
else
  if sudo dd if=/dev/zero of=/swapfile bs=1M count=1024 status=none \
     && sudo chmod 600 /swapfile && sudo mkswap /swapfile >/dev/null && sudo swapon /swapfile; then
    grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab >/dev/null
    good "Added 1 GB of extra memory on the disk"
  else
    fix "Could not add extra memory. See the Day 3 setup guide, 'If something goes wrong'."
  fi
fi

say "3/5  Signed in to AWS"
if ARN=$(aws sts get-caller-identity --query Arn --output text 2>/dev/null); then
  good "Signed in as $ARN"
  aws configure set region "$REGION" && good "Region is Mumbai ($REGION)"
else
  fix "This VM is not signed in to AWS. See the Day 3 setup guide, 'Sign your VM in to AWS'."
fi

if [ -n "${ARN:-}" ]; then
  say "4/5  Allowed to build"
  # --dry-run asks AWS 'may I?' and builds nothing.
  DRY=$(aws ec2 create-security-group --dry-run --group-name day3-check --description check 2>&1)
  if grep -q DryRunOperation <<<"$DRY"; then
    good "Allowed to build servers"
  else
    fix "Not allowed to build servers. See the Day 3 setup guide, 'Sign your VM in to AWS'."
  fi
  aws s3api list-buckets >/dev/null 2>&1 && good "Allowed to use storage" \
    || fix "Not allowed to use storage (S3). See the Day 3 setup guide, 'Sign your VM in to AWS'."
  VPC=$(aws ec2 describe-vpcs --filters Name=is-default,Values=true --query 'Vpcs[0].VpcId' --output text 2>/dev/null)
  case "$VPC" in vpc-*) good "Default network is there" ;;
    *) fix "No default network in Mumbai. Run: aws ec2 create-default-vpc    then this script again." ;; esac
  # New accounts may only run a few machines at once. Today needs room for one more (2 vCPUs).
  QUOTA=$(aws service-quotas get-service-quota --service-code ec2 --quota-code L-1216C47A --query Quota.Value --output text 2>/dev/null | cut -d. -f1)
  USED=$(aws ec2 describe-instances --filters Name=instance-state-name,Values=running \
    --query 'Reservations[].Instances[].CpuOptions.[CoreCount,ThreadsPerCore]' --output text 2>/dev/null | awk '{n+=$1*$2}END{print n+0}')
  if [[ "$QUOTA" =~ ^[0-9]+$ ]]; then
    if [ $((USED + 2)) -le "$QUOTA" ]; then good "Room for one more server ($USED of $QUOTA vCPUs in use)"
    else fix "No room for one more server ($USED of $QUOTA vCPUs in use). Ask your instructor which machine to stop."; fi
  fi
  if CLUSTERS=$(aws eks list-clusters --query 'clusters' --output text 2>/dev/null); then
    [ -n "$CLUSTERS" ] && echo "  NOTE   Your Kubernetes cluster is still running ($CLUSTERS). It costs money every hour. Ask your instructor if you should delete it."
  else
    echo "  NOTE   Could not check for Kubernetes clusters. Look in the AWS website, under EKS."
  fi
fi

if [ $bad -eq 0 ]; then
  say "5/5  Download Terraform's AWS plugin now (1 to 3 minutes), so class starts fast"
  # terraform init only downloads. It builds nothing.
  if (cd "$(dirname "$0")/../warmup" && terraform init -input=false >/dev/null); then good "Plugin downloaded"
  else fix "The plugin did not download. Check the disk space above, then run this script again."; fi
fi

echo
if [ $bad -eq 0 ]; then echo "Day 3 ready."; else echo "Not ready yet. Do what the FIX lines say, then run this script again."; fi
exit $bad
