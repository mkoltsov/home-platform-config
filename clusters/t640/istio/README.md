# Deferred mesh phase

After the approved native deployment and Git rollback are healthy, review a separate Istio rollout. Render the upstream Istio `1.32.1` OCI charts by digest:

- `oci://ghcr.io/istio/release/charts/base@sha256:89e2e42ca40fefa95df59053b8fbf3658b08b825bd93be8f035e89be759ea831`
- `oci://ghcr.io/istio/release/charts/cni@sha256:c15f7c0f5e5f129b302548783768212c6df929ec18257814100235671a2a0904`
- `oci://ghcr.io/istio/release/charts/istiod@sha256:9ff6144cf22f5d0da77a9c05daba036a0d7e92594eaaac438935d23433c929e4`

Use `--set defaultRevision=1-32-1` for the base chart and `--set revision=1-32-1` for istiod with the adjacent values files. Approve the mesh infrastructure namespace and reviewed versions separately. The CNI chart is required for the restricted scanner application namespace, so the application pod needs no privileged mesh init container.

Validate the two K3s CNI paths and the package patches before use. Start without an Istio ingress gateway or Gateway API. Verify existing CRD ownership and version before any later gateway. Use a revisioned installation and enable injection first in only the approved workload namespace. The scanner currently opts out of injection and denies pod ingress and egress. Enabling it needs its own reviewed Helm change with only the necessary control-plane connectivity, a verified rollout and a workload-level revert. Keep the restricted Pod Security labels and verify host services afterward.
