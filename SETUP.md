> **The program now runs on AWS.** Use the setup guide shared in the cohort channel for each day. The Google Cloud steps below are kept only for reference.

# Setup: your Google Cloud workspace for the program

Everything in this program runs on **Google Cloud (GCP)**, in your own project. You work on **your own small Linux machine in Google Cloud** (a virtual machine, or VM, called `fde-vm`). You open its terminal from your browser, so you install nothing on your laptop.

By the end you will have:

- your own **VM** `fde-vm` (Ubuntu), with all the tools installed by one script;
- your own **Kubernetes cluster** (GKE) called `fde`, with 2 small machines, in Mumbai;
- your own **image registry** (Artifact Registry) called `claimdesk`, where your app's images are stored;
- your own **copy of the course repo** on GitHub, for handing in your work.

**Time:** about 40 minutes, much of it waiting.

**How to read the steps:** each grey box holds **one command**. Copy one box, paste it into the terminal, press Enter, and wait for it to finish before the next box. Where you see `YOUR_PROJECT_ID`, put your own Project ID.

**Copy and paste in the VM terminal:** selecting text with the mouse copies it, and **Ctrl + V** pastes. Do not press Ctrl + C to copy in the terminal: there, Ctrl + C stops the running command.

---

## Part A: create your VM (in Cloud Shell, about 10 minutes)

You use Cloud Shell, the terminal built into the Google Cloud website, only for these first steps.

### 1. Open Cloud Shell

1. Sign in to https://console.cloud.google.com with your Google account.
2. At the top of the page, pick your project in the project selector. Note its **Project ID** (for example `fde-priya-12345`).
3. Click the **Activate Cloud Shell** button (the `>_` icon, top right). A terminal opens at the bottom of the page. Click **Authorize** if asked.

### 2. Point Cloud Shell at your project

```
gcloud config set project YOUR_PROJECT_ID
```

### 3. Switch on the Google services we use

```
gcloud services enable compute.googleapis.com container.googleapis.com artifactregistry.googleapis.com cloudbuild.googleapis.com
```

One command, one line. It switches on virtual machines (Compute Engine), Kubernetes (GKE), the image registry and Cloud Build. It takes 1 to 3 minutes and ends with "Operation ... finished successfully".

### 4. Create your VM

```
gcloud compute instances create fde-vm --zone asia-south1-a --machine-type e2-medium --image-family ubuntu-2404-lts-amd64 --image-project ubuntu-os-cloud --boot-disk-size 30GB
```

This creates an Ubuntu machine called `fde-vm` in Mumbai, with 2 shared CPUs, 4 GB of memory and a 30 GB disk. It takes about a minute and ends with a table that shows STATUS **RUNNING**.

- A warning about the disk size ("poor I/O performance") is normal. Ignore it.
- If it says a service account `...-compute@developer.gserviceaccount.com` was not found, the services from step 3 are still starting. Wait 2 minutes and run it again.

You can close Cloud Shell now.

---

## Part B: set up your VM (about 30 minutes)

### 5. Open your VM's terminal

1. In the Google Cloud website, open the menu (top left), then **Compute Engine**, then **VM instances**.
2. In the row for `fde-vm`, click **SSH**. A new browser window opens with a terminal on your VM. Click **Authorize** if asked.

From here on, **every command runs in this VM terminal**, unless a step says otherwise.

### 6. Get the course code

```
git clone https://github.com/ayushrajsd/k-square-learner-repo ~/fde
```

```
cd ~/fde
```

### 7. Install all the tools (one script, about 5 minutes)

```
bash scripts/setup-vm.sh
```

This installs the Google Cloud CLI (`gcloud`), `kubectl` with its GKE sign-in plugin, Docker, Python with the helper-script packages, and `nano` (a simple text editor). It asks you nothing; it just runs. On a VM that was started a few minutes ago it may first wait for Ubuntu's own updates to finish. It ends with "Done." and a list of what was installed.

**Then close this SSH window and open a new one** (step 5 again). Docker only works without `sudo` after you reconnect. In the new window your prompt starts with `(fde-venv)`: that is expected, it is the Python space for the helper scripts.

### 8. Sign in to Google Cloud on the VM

```
gcloud auth login --no-launch-browser
```

1. If it says you are running on a Google Compute Engine virtual machine and asks "Do you want to continue (Y/n)?", type Y and press Enter. This is normal: the VM is only yours. It then prints a long link. Copy it into a new browser tab.
2. Choose your Google account. If the page shows tick boxes, tick **Select all**. Click **Allow**.
3. Google shows a code. Copy it, paste it back into the VM terminal, and press Enter.

It ends with "You are now logged in as ...".

```
gcloud config set project YOUR_PROJECT_ID
```

```
gcloud auth configure-docker asia-south1-docker.pkg.dev --quiet
```

The last command lets Docker on your VM send images to your registry in Mumbai. It prints "Docker configuration file updated."

```
gcloud auth application-default login --no-launch-browser
```

A second sign-in, used by Terraform from Day 2 (Terraform does not use the first one). Same steps as above: type Y if asked, open the link, choose your account, tick **Select all** if shown, click **Allow**, and paste the code back. It ends with "Credentials saved to file".

### 9. Create your Kubernetes cluster (5 to 8 minutes)

```
gcloud container clusters create fde --zone asia-south1-a --num-nodes 2 --machine-type e2-standard-2 --disk-size 50
```

This creates a cluster called `fde` with 2 small machines in Mumbai. Wait until it ends with a table that shows STATUS **RUNNING**. When it finishes, kubectl is already connected to it.

### 10. Create your image registry

```
gcloud artifacts repositories create claimdesk --repository-format=docker --location=asia-south1
```

It prints "Created repository [claimdesk]."

### 11. Let your cluster download images from your registry

```
gcloud projects add-iam-policy-binding $(gcloud config get-value project) --member="serviceAccount:$(gcloud projects describe $(gcloud config get-value project) --format='value(projectNumber)')-compute@developer.gserviceaccount.com" --role=roles/artifactregistry.reader --condition=None
```

One long command. It gives your cluster's machines permission to read images from your registry. Some projects have this already; running it again does no harm. It ends with a list of permissions (a "bindings" list).

### 12. Check kubectl can reach your cluster

```
kubectl get nodes
```

You should see **2 nodes** with STATUS **Ready**.

### 13. Run the setup check

```
cd ~/fde
```

```
bash scripts/check-setup.sh
```

Every line should say **OK**. If one says **MISSING**, see "If a check fails" at the end.

### 14. Download the base images (once)

Day 1 builds the app on top of these two Python images. Downloading them now saves waiting in class. The VM keeps them on its disk.

```
docker pull python:3.12
```

```
docker pull python:3.12-slim
```

### 15. Your own copy on GitHub (in your browser)

You hand in each day's work on GitHub, in your own copy (a fork) of the course repo. You do this once, on github.com.

1. No GitHub account yet? Create one at https://github.com/signup.
2. Sign in and open https://github.com/ayushrajsd/k-square-learner-repo.
3. Click **Fork** (top right), then **Create fork**.

You now have your own copy at `https://github.com/YOUR_GITHUB_USERNAME/k-square-learner-repo`. Each day's task ends with a short "Hand in your work" step that uses it.

### 16. Stop everything until class

Your VM and your cluster's machines cost money every hour they run. Stop them as soon as the check says OK. In the VM terminal:

```
gcloud container clusters resize fde --zone asia-south1-a --num-nodes 0 --quiet
```

```
sudo poweroff
```

The first command stops the cluster's machines (the cluster itself is kept). The second stops the VM; the SSH window then says it lost the connection. That is expected. Your files, your tools and your sign-in are all kept on the VM's disk. A stopped VM costs only a little, for its disk.

---

## Every day: starting and stopping

**Start of the day:**

1. In the Google Cloud website, open **Compute Engine**, then **VM instances**. Tick `fde-vm` and click **Start / Resume** (top of the list). Wait until it shows a green tick, then click **SSH**.
2. In the VM terminal, start the cluster's machines. **On Day 1:**

```
gcloud container clusters resize fde --zone asia-south1-a --num-nodes 2 --quiet
```

**From Day 2 on** (Terraform manages the cluster and there is a database too), use the start script instead. It starts the database, then the cluster's machines, and connects kubectl (3 to 5 minutes):

```
bash ~/fde/scripts/start-day.sh
```

3. Then:

```
cd ~/fde
```

```
git fetch --tags --force
```

```
kubectl get nodes
```

You are ready when `kubectl get nodes` shows 2 nodes Ready.

**End of the day,** in the VM terminal. **On Day 1:**

```
gcloud container clusters resize fde --zone asia-south1-a --num-nodes 0 --quiet
```

**From Day 2 on**, instead:

```
bash ~/fde/scripts/stop-day.sh
```

It stops the cluster's machines and the database. Their data is kept. Two yellow warnings about "Resource targeting" are expected. **Then, every day,** stop the VM:

```
sudo poweroff
```

**Need a second terminal?** Click **SSH** on `fde-vm` again. Each SSH window is a separate terminal on the same VM.

**Editing a file:** `nano FILENAME` opens it. Use the arrow keys to move, type to change, **Ctrl + O** then **Enter** to save, and **Ctrl + X** to close.

---

## If a check fails

| What you see | What to do |
|---|---|
| `The project property is set to the empty string`, or the wrong project | Run `gcloud config set project YOUR_PROJECT_ID` again. |
| `Billing must be enabled` or `requires billing` | Billing is not switched on for your project. Switch it on, then try again. |
| `PERMISSION_DENIED` right after step 3 | Wait 2 to 5 minutes and try again. New services take a few minutes to work everywhere. |
| `PERMISSION_DENIED` for more than 5 minutes | Check your project (`gcloud config get-value project`). If it is right, your account needs the Owner role on the project. |
| `Request had insufficient authentication scopes` | You are not signed in as yourself on the VM. Do step 8 again. |
| **MISSING** next to "Signed in to gcloud as you" | Do step 8 again. |
| `permission denied while trying to connect to the Docker daemon` | You did not reconnect after step 7. Close the SSH window and open a new one. |
| **MISSING** next to "Docker can sign in to the registry" | Run `gcloud auth configure-docker asia-south1-docker.pkg.dev --quiet`. |
| `gke-gcloud-auth-plugin ... not found` | Run `bash scripts/setup-vm.sh` again from `~/fde`. |
| `Could not get lock /var/lib/dpkg/lock-frontend` | Ubuntu is still installing its own updates. Wait 5 minutes and run the command again. |
| VM creation says `does not have enough resources` or `ZONE_RESOURCE_POOL_EXHAUSTED` | Run the step 4 command again with `--zone asia-south1-b`. Only the VM moves; nothing else changes. |
| Cluster creation fails with a **quota** or resources message | Run it with `--zone asia-south1-b`. Then use `asia-south1-b` instead of `asia-south1-a` in the two resize commands and in `get-credentials`. |
| **MISSING** next to "Docker works without sudo" | Close the SSH window and open a new one. |
| `Reauthentication required` or `invalid_grant` | Your sign-in expired. Do step 8 again. |
| A pod shows `ImagePullBackOff` with `403` or `denied` | Do step 11 again, then wait a minute. |
| `kubectl`: `connection refused` or `no configuration` | Run `gcloud container clusters get-credentials fde --zone asia-south1-a`. |
| `kubectl get nodes` shows no nodes | The cluster's machines are stopped. Run the resize command with `--num-nodes 2`. |
| **MISSING** next to "Terraform is installed" | Run `bash scripts/setup-vm.sh` again from `~/fde`. |
| **MISSING** next to "Terraform can sign in to Google as you", or Terraform says `insufficient authentication scopes` or `could not find default credentials` | Run `gcloud auth application-default login --no-launch-browser` (step 8). |
| `No module named httpx` | Run `source ~/fde-venv/bin/activate`. |
| The SSH window closed or froze | Click **SSH** on `fde-vm` again. Your VM keeps running and your files are kept. |
| `fatal: destination path ... already exists` | You cloned before. Skip the clone and run `cd ~/fde`. |

Still stuck after 15 minutes? Ask for help, and share the command you ran, the full error message and your Project ID.
