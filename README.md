# Shortlist on Azure

Shortlist is a job tracker. Add a company and role, move the application to Interview, then reload the page. The data stays in that browser on the same site.

![Sample application board](evidence/shortlist.png)

## What broke and how it recovered

| Question                                                     | What happened                                                                                            |
| ------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------- |
| Can a deployment fail even when the process is running?      | The new homepage returned 503. The rollback moved its 10% share of traffic back to the working revision. |
| How do you distinguish a DNS problem from a database outage? | An incorrect address reproduced the error. Restoring the private mapping returned the API to HTTP 200.   |
| What happens when Kubernetes loses a pod?                    | A replacement became ready. In a separate CPU test, AKS increased the replica count from three to six.   |

The private network lab checks the path to SQL. It never stores job applications. These projects were developed with AI assistance.

[Interactive walkthrough](Learn.html) | [Delivery run](evidence/pipeline.log) | [Rollback](evidence/rollback.log) | [Network test](evidence/network.log) | [AKS results](evidence/aks.log)

## Run locally

Start Docker and run these commands from the repository root.

    python3 scripts/check-prose.py
    python3 -m unittest discover -s app -v
    bash scripts/local.sh

Open http://127.0.0.1:4817. Stop with Ctrl+C. To reproduce the local Kubernetes test, use an isolated kubeconfig and an empty kind cluster.

    mkdir -p .local
    export KUBECONFIG="$PWD/.local/kubeconfig"
    kind create cluster --name joblab
    docker build -t joblab:1 app
    docker pull prom/prometheus:v3.5.0
    docker pull grafana/grafana:12.3.1
    bash scripts/load.sh joblab:1 prom/prometheus:v3.5.0 grafana/grafana:12.3.1
    bash scripts/install.sh
    kubectl -n joblab port-forward svc/prometheus 19090:9090

In a second shell with the same KUBECONFIG, run `bash scripts/drill.sh`. It expects the failing Helm upgrade to roll back. Grafana is available via `kubectl -n joblab port-forward svc/grafana 13000:3000`. Sign in as admin with the generated password in the dashboard secret. The monitoring storage is ephemeral. Delete the lab with `kind delete cluster --name joblab`.

## Check the project

Run `bash scripts/verify.sh` with Python 3, Helm 3 and Terraform installed. It checks the copy, Python tests, shell syntax, Helm templates and Terraform configuration without creating Azure resources. The wording check draws on [baihua](https://github.com/F2077/baihua) and [anti-vibe-writing](https://github.com/weijt606/anti-vibe-writing). It flags phrases for review and leaves the files unchanged. A [Slop Cop](https://github.com/howshannon/slop-cop) review caught a data-loss bug in the tracker. When a saved list could not be read, the old code could replace it with samples. The tracker now preserves the original data and tells you when saving has stopped.

With Playwright and Chromium installed, run `node scripts/browser.cjs` while the local tracker is open. The test uses an isolated browser profile. It checks adding, moving and deleting applications, a stale second tab, unreadable records, unavailable release metadata and a failed storage write. See [browser results](evidence/browser.log).

The original Azure resources and temporary build agent were removed after testing. The SQL hostname in the network log has been anonymized.

## Recreate in Azure

Use a disposable subscription with sufficient quota. Review cost and regional availability first. An alert does not cap costs. The SQL database, gateway, NAT, compute, registry and logging can consume credit. Keep .local, state, kubeconfigs and SSH keys private. Never run a pipeline from an untrusted branch on a signed-in machine.

    mkdir -p .local
    az login
    export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
    export TF_VAR_prefix=youruniquelab
    export TF_VAR_location=eastus
    for lab in platform network cluster; do terraform -chdir=infra/$lab init; done

Use a unique lowercase alphanumeric prefix under 16 characters. The budget script configures a subscription-wide monthly budget of 5 in the billing currency with 80% and 100% email alerts. Check for an existing budget named shortlist-lab first. Register the resource providers for App, ContainerRegistry, OperationalInsights, Insights, ManagedIdentity, KeyVault, Network, Compute, Sql, ContainerService and Storage if needed.

### 1. Build and release

Run `bash scripts/platform.sh` to create the registry, managed identity, Key Vault, log workspace and Container Apps environment, push v1 and deploy it. The bootstrap uses a targeted apply before a full apply because the image must exist. The vault contains no application secrets. The app uses a managed identity for image pulls.

Build 20261213.1 stopped before checkout because the hosted pool had no agent. Build 20261213.2 ran the tests, built the image and deployed version 2. The Azure Pipelines definition uses a dedicated ShortlistLab agent in Default. The run used a temporary Mac agent with Docker and a signed-in Azure CLI. The runner was removed after use. Register an isolated replacement and authorize only this pipeline before rerunning. Normal app changes build and test. Select deploy and pass the matching prefix for a release. A successful candidate check promotes the new revision. Use a scoped federated service connection for a permanent shared pipeline.

Run `bash scripts/rollback.sh` only in an isolated demo. It routes 10% to a deliberate homepage failure, checks the failing revision and restores the known-good one. Health checks alone did not catch the broken homepage.

### 2. Network isolation

    mkdir -p .local
    ssh-keygen -t rsa -b 3072 -f .local/labkey
    export TF_VAR_public_key="$(cat .local/labkey.pub)"
    TF_VAR_location=westus2 terraform -chdir=infra/network apply
    pwsh -File scripts/Test-Network.ps1 -Prefix "$TF_VAR_prefix"
    bash scripts/dns-drill.sh

West US 2 rejected SQL provisioning during the test. The VMs and private endpoint stayed in West US 2. The Azure CLI created the server and database in West US 3 and the private endpoint in West US 2. The Terraform files describe the final layout. A fresh deployment of that whole layout in one apply remains untested.

The HTTP gateway exposes only a synthetic network check. The web and API VMs have private IPs and outbound NAT. Inbound rules allow the upstream subnet on TCP 8080. The API resolves the SQL hostname through private DNS and requires a 10.46.3.0/24 result before opening TCP 1433. The database uses Entra authentication and public access is disabled. This is a DNS and TCP check, with no SQL queries or personal information. The DNS drill briefly overrides the API host's name resolution, then restores it. Verify the full request again. Replace the lab HTTP listener with TLS before using real data.

### 3. Kubernetes operations

    terraform -chdir=infra/cluster apply
    export KUBECONFIG="$PWD/.local/aksconfig"
    az aks get-credentials -g "$TF_VAR_prefix-k8s" -n shortlist --file "$KUBECONFIG"
    bash scripts/install.sh --set image="${TF_VAR_prefix}acr.azurecr.io/shortlist:v1" --set autoscale=true
    bash scripts/aks-drill.sh

AKS uses a single node. Three application pods provide redundancy for a pod failure. The autoscaler targets 60% CPU utilization with three to six replicas. The chart also includes internal Prometheus and Grafana services, alert rules and a dashboard. The separate local Helm drill covers readiness failures and degraded replica counts.

## Clean up

Destroy only the dedicated lab resources in their original working directories with their original state and subscription. Review each plan.

    terraform -chdir=infra/cluster destroy
    TF_VAR_location=westus2 terraform -chdir=infra/network destroy
    terraform -chdir=infra/platform destroy
    az group list --query '[].name' -o table

Check that the three groups and AKS managed node group have disappeared. The private Git repository, build history and subscription budget are separate from the resource groups.
