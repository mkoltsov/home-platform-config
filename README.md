# Home platform configuration

This public repository holds the t640 Helm chart, Argo CD resources, host collector and publisher configuration, and Grafana OpenTofu module. The application and image release workflows live in `mkoltsov/home-perimeter`. Raw household data, router and GitHub credentials, kubeconfig, and Grafana state stay outside this repository.

## Validate configuration on a clean checkout

Use the checksum-pinned CI tools on Linux amd64. The config workflow runs on a GitHub-hosted runner with read-only permissions and synthetic inputs.

```bash
tools=$(mktemp -d)
bash scripts/install-ci-tools.sh "$tools"
export PATH="$tools:$PATH"
bash scripts/check-gitops.sh
bash scripts/check-grafana.sh
```

The t640 values keep the release digest empty until a trusted build exists. CI renders both the reviewed t640 values and a synthetic immutable digest and verifies that enabled workloads use the exact configured digest. The production release change sets only `image.digest` in `charts/home-perimeter/values-t640.yaml`.

## t640 bootstrap after scope approval

The approved Kubernetes v1.37.4 rollout uses the [single-node kubeadm procedure](clusters/t640/kubeadm/README.md). The K3s notes below describe the alternative distribution path and its release gate.

1. Verify a supported stable K3s build with fixes for CVE-2026-124275 and CVE-2026-126533. Recheck the Helm, Argo CD, Istio and Kubernetes patches. Confirm Pod and Service ranges against the raw host routes, guest and IoT segments, and VPN routes. Record the host firewall, free disk, Nest/Aqara health, Alloy scrape freshness, and backup access. Keep local IPv6 and discovery available.
2. Use `clusters/t640/k3s-config.yaml.example` only after selecting the private bind address and verifying API reachability from approved admin clients and the cluster. Keep the API behind private access, the kubeconfig owner-only, Traefik and ServiceLB disabled, and network policy enabled. Confirm the host and router policy permit the intended traffic only. Back up the datastore, server token and any persistent volumes separately off-host. Recheck free disk and household service health after pulls.
3. Review the non-HA Argo CD `v3.6.6` install manifest from its official release tag. Keep the Argo server on a ClusterIP with an authenticated private admin path. Install the dedicated restricted namespace before the AppProject and Application. Use the exact HTTPS config repository with anonymous read access. The t640 workload pulls the public GHCR image anonymously by digest.
4. Retain a tested baseline digest A and a distinct promoted digest B in public GHCR. For every promotion, verify anonymous access to the exact manifest digest and its linux/amd64 image, record the source commit, open a config PR with the digest change, obtain independent review, and check the hosted render. Argo renders the chart. Manually sync the reviewed full Git SHA, then verify Argo reports that revision and the Deployment and a fresh Ready pod use the expected image. Hosted runners require no home-network access or kubeconfig.
5. Prove rollback by reverting the digest-change commit with review, manually syncing the revert SHA, and confirming a fresh Ready pod runs A. Verify Nest, Aqara, Alloy and other household services afterward. Record each reviewed revision, digest, pod status and timestamp. The absent-digest starting configuration is not the known-good workload baseline.
6. [Mesh configuration](clusters/t640/istio/README.md), [host pilot](hosts/t640/README.md) and [Grafana provisioning](grafana/README.md) each require separately approved changes. Keep the initial Kubernetes workload isolated. Host manual collection must remain independent of cluster restart or rollback.

Use your GitHub plan's branch protection to require passing checks and independent review where available. Verify the actual account capability and reviewer eligibility before enabling automated promotion. Hosted workflow runs should carry no cluster, home-network or Grafana credentials.
