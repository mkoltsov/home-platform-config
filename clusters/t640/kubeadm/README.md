# Single-node kubeadm on t640

Use this bootstrap for the approved Kubernetes `v1.37.4` rollout. The public examples contain only a documentation IP address and candidate cluster ranges. Keep the filled configuration, network review, backups, and kubeconfig owner-only outside Git.

## Versions and provenance

- Use matching Kubernetes `kubeadm`, `kubelet`, and `kubectl` `v1.37.4`. The t640 bootstrap used the [standalone Linux amd64 binaries](https://kubernetes.io/releases/download/) from the pinned release and verified each published SHA-256 before installing under `/opt/home-perimeter/kubernetes/bin`. The signed [v1.37 Debian package index](https://pkgs.k8s.io/core:/stable:/v1.37/deb/) provides an alternative packaging path. The [v1.37.4 release](https://github.com/kubernetes/kubernetes/releases/tag/v1.37.4) contains the fixes for CVE-2026-124275 and CVE-2026-126533.
- Kubernetes 1.37 uses [containerd 2.3 or 2.4](https://github.com/containerd/containerd/blob/v2.3.8/RELEASES.md#kubernetes-support). Install [containerd 2.3.8 LTS](https://github.com/containerd/containerd/releases/download/v2.3.8/containerd-2.3.8-linux-amd64.tar.gz) with SHA-256 `71ff9e76ddf3091f3e8a19dac67a13ebdaa2c3c6d1202b582d30321208fe6597` and [runc 1.5.3](https://github.com/opencontainers/runc/releases/download/v1.5.3/runc.amd64) with SHA-256 `50dcc0b257d724fe07f3852c2dda52340223f038227c7572644eec870741223e`. Place the verified containerd executables and `runc` under `/opt/home-perimeter/kubernetes/bin`. The dedicated service resolves those binaries first and keeps its own socket, runtime state, and data root.
- [Calico 3.33.1](https://github.com/projectcalico/calico/releases/tag/v3.33.1) supports NetworkPolicy. Tigera [tests Calico 3.33 against Kubernetes 1.37](https://docs.tigera.io/calico/latest/getting-started/kubernetes/requirements). This rollout uses the `crd.projectcalico.org/v1` backing CRDs with the aggregated Calico API server disabled. Verify the [v1 backing CRD chart](https://github.com/projectcalico/calico/releases/download/v3.33.1/crd.projectcalico.org.v1-v3.33.1.tgz) SHA-256 `47dc536203e6b68e011bdc46a518bd5c7d8b5fb0a6b97cb84734162d86230db1` and the [operator chart](https://github.com/projectcalico/calico/releases/download/v3.33.1/tigera-operator-v3.33.1.tgz) SHA-256 `cf1f816efc484fbe0a21a54718e92f0375dd8593ae97567a51730ac759f90828` before rendering. Keep a single Calico CRD family. Review adoption of the native `projectcalico.org/v3` CRDs as a separate migration.
- Use [Argo CD 3.6.6 non-HA](https://raw.githubusercontent.com/argoproj/argo-cd/3d73af9026d331c8f939192cf76d7114dd39d8b7/manifests/install.yaml), SHA-256 `5c6cc5d6f5ceb096106c593680ef0b99c49e70a0186bc8cd6f8c8ea868025d5e`. Use the built-in ClusterIP and an authenticated private admin path.

Recheck each pin against upstream stable releases and relevant security advisories at deployment. Copy all downloads to a private staging directory and verify exact digests before extraction or apply.

## Network and host prerequisites

1. Capture live system and user service health, firewall rules, IPv4 and IPv6 routes and policy routes, IP forwarding and swap values, free disk, and existing container runtime use. Verify backup access and a recovery path that does not depend on remote cluster access. Confirm `cgroups` v2, a supported and patched host kernel, `overlay`, `br_netfilter` and `vxlan` support, and the supported nft-backed iptables userspace.
2. Verify Pod and Service CIDRs are disjoint from each other, the raw t640 routes, the router's configured trusted, guest and IoT ranges, and active or configured VPN routes. Confirm the host's intended IPv4 source and substitute it for every `192.0.2.37` value. Select the Pod range in both kubeadm and Calico. The cluster is IPv4-only. Preserve host IPv6 and Matter discovery.
3. Review the effective host firewall before enabling IPv4 forwarding. Permit the approved admin path and required node and Pod paths only. Verify denied access from excluded zones with owner-approved test clients. Account for node and Pod access to the API on TCP `6443`, control-plane access to the kubelet on TCP `10250`, and Calico Typha traffic on TCP `5473` if deployed. Calico uses VXLAN, no BGP, and no HostPorts. There is no peer node requiring inbound VXLAN. Keep cluster and kubelet listeners off the WAN. Preserve household forwarding policy and access to existing host services.
4. Back up the prescope firewall, sysctl, package, service, and runtime configuration. Review swap handling and any existing CNI paths before changing them. Prepare a same-host console fallback before touching forwarding. Backups and administrative configuration stay outside this repository.

## Bootstrap sequence

1. Stage the scoped firewall in `/etc/home-perimeter-kubernetes/fence.nft` through the reviewed `home-perimeter-kube-fence` unit. Save the private before-state as `/etc/home-perimeter-kubernetes/nftables-before.nft`. Confirm the fence is active before enabling forwarding or starting kubelet. Copy the runtime config to `/etc/home-perimeter-kubernetes/containerd.toml` and the service example to `/etc/systemd/system/home-perimeter-containerd.service` in the approved maintenance window. Start the dedicated runtime. Confirm both CRI plugins load and only the expected private Unix socket is present. Confirm `SystemdCgroup` and the verified `runc` path on the isolated runtime. Keep package-provided container services under their existing names and state.
2. Validate `/etc/home-perimeter-kubernetes/init.yaml` with `kubeadm config validate --config`. Run official preflight checks with the exact config. Verify `kubeadm config images list --config` matches the approved release and record pulled component image digests. Initialize with `kubeadm init --config` after the network and recovery prerequisites pass. The control plane starts with the default scheduling taint. Store the owner-only admin kubeconfig and expire any bootstrap token after verification.
3. With the verified Calico archives in the working directory and an owner-approved `calico-values.yaml`, apply the backing CRDs before the operator. Use `pipefail` when applying rendered CRDs.

   ```bash
   set -o pipefail
   helm template calico-crds ./crd.projectcalico.org.v1-v3.33.1.tgz \
     --api-versions admissionregistration.k8s.io/v1/MutatingAdmissionPolicy \
     | kubectl apply --server-side -f -
   helm upgrade --install tigera-operator ./tigera-operator-v3.33.1.tgz \
     --namespace tigera-operator --create-namespace -f ./calico-values.yaml
   ```

4. After creating the Calico installation, remove the control-plane scheduling taint on the approved single node. Verify the node is Ready, Calico reports Available, CoreDNS works, and the API and kubelet listeners use their approved bind addresses. Prove both a permitted and denied exchange with disposable restricted pods against a known in-cluster endpoint. Remove the test namespace after collecting the result. Verify no household zone gained new access to the API or kubelet.
5. Install reviewed Argo CD in its own namespace. Apply the existing restricted `home-perimeter` namespace, then the scoped AppProject and Application. Manually sync the reviewed Git revision. Verify a Ready Pod, the revision, and its exact public GHCR image ID. Back up etcd with a version-compatible client, the Kubernetes PKI, and any allocated persistent volumes in protected off-host storage. Recheck household services and filesystem headroom.

## Rollback

For an application regression, sync the reviewed Git revert and verify the previous tested image digest is Ready. Leave the control plane, CNI, and shared host services running.

For an abandoned new cluster, capture private diagnostics, back up desired data, and use Kubernetes' [reset procedure](https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-reset/) with the dedicated CRI socket. Uninstall only the resources and CNI files created by this rollout. Reset does not clear kube-proxy rules or CNI files. Compare to the captured baseline and remove only cluster-owned state and rules. Never flush shared nftables or iptables tables. Stop and remove the dedicated runtime only after its workloads are gone. Restore each approved host setting to its captured value. Recheck household services, including Nest, Aqara, and Alloy, before closing the maintenance window.
