# Isolated Istio pilot on t640

The pilot uses Istio `1.32.1` revision `1-32-1` on the t640 kubeadm cluster. Istio 1.32 supports Kubernetes 1.37. The pinned CNI node agent chains after Calico, whose installed configuration is `/etc/cni/net.d/10-calico.conflist` with plugin binaries in `/opt/cni/bin`. The CNI needs host access in the dedicated `istio-system` infrastructure namespace. The scanner stays in its existing restricted namespace and keeps its default-deny network policy. [Istio support matrix](https://istio.io/latest/docs/releases/supported-releases/) · [Istio CNI behavior](https://istio.io/latest/docs/setup/additional-setup/cni/)

## Install after rollout approval

Run from the platform repository root with the locally approved t640 kubeconfig. Confirm the node, Calico, CoreDNS, and scanner are healthy and the Istio release names and pilot namespaces are unused. Confirm the live Calico CNI paths before installing the chained plugin. The control plane has one replica because there is no resource metrics API on this cluster. The pilot installs the sidecar control plane and CNI with no Gateway API CRDs or gateway workloads.

```sh
mesh=clusters/t640/istio
kubectl get nodes
kubectl -n calico-system rollout status daemonset/calico-node --timeout=120s
kubectl -n home-perimeter rollout status deployment/home-perimeter --timeout=120s
kubectl create namespace istio-system
kubectl label namespace istio-system pod-security.kubernetes.io/enforce=privileged

helm install istio-base \
  oci://ghcr.io/istio/release/charts/base@sha256:89e2e42ca40fefa95df59053b8fbf3658b08b825bd93be8f035e89be759ea831 \
  -n istio-system --set defaultRevision=1-32-1 --wait --timeout 3m
helm install istio-cni \
  oci://ghcr.io/istio/release/charts/cni@sha256:c15f7c0f5e5f129b302548783768212c6df929ec18257814100235671a2a0904 \
  -n istio-system -f "$mesh/values-cni.yaml" --wait --timeout 3m
kubectl -n istio-system rollout status daemonset/istio-cni-node --timeout=120s
kubectl -n calico-system rollout status daemonset/calico-node --timeout=120s
helm install istiod \
  oci://ghcr.io/istio/release/charts/istiod@sha256:9ff6144cf22f5d0da77a9c05daba036a0d7e92594eaaac438935d23433c929e4 \
  -n istio-system --set revision=1-32-1 \
  -f "$mesh/values-control-plane.yaml" --wait --timeout 3m
kubectl -n istio-system rollout status deployment/istiod-1-32-1 --timeout=120s
kubectl -n istio-system get services
```

Stop if the CNI or control plane fails readiness, Calico regresses, or any mesh Service exposes an external address. Verify that the chosen CNI entry retains Calico before creating a mesh pod. Apply the namespace policy before the workload. The pilot permits DNS to CoreDNS and TLS xDS to the revisioned Istiod service on TCP 15012. It denies pod ingress and all other egress. The smoke pod uses the approved scanner image for an isolated health check with no household inputs or Service. [Istio port reference](https://istio.io/latest/docs/ops/deployment/application-requirements/)

```sh
kubectl apply -f "$mesh/pilot-namespace.yaml"
kubectl get namespaces -l istio.io/rev=1-32-1
kubectl apply -f "$mesh/pilot-smoke.yaml"
kubectl -n home-perimeter-mesh-pilot wait --for=condition=Ready \
  pod/perimeter-mesh-smoke --timeout=120s
kubectl -n home-perimeter-mesh-pilot get pod perimeter-mesh-smoke \
  -o jsonpath='{.spec.containers[*].name}{"\n"}{.spec.initContainers[*].name}{"\n"}'
kubectl -n home-perimeter-mesh-pilot get networkpolicy mesh-pilot-egress
istioctl proxy-status -n home-perimeter-mesh-pilot
istioctl proxy-config secret perimeter-mesh-smoke -n home-perimeter-mesh-pilot
```

Expect only the pilot namespace to carry the revision, an injected `istio-proxy`, and no privileged `istio-init` container. Use Istioctl `1.32.1` to verify the proxy is synchronized to revision `1-32-1` and has an active workload certificate. Recheck scanner readiness, Argo sync, Calico and CoreDNS health, and the t640 household services. The pilot does not verify routed application traffic because it exposes no application Service.

## Roll back the pilot

Delete the pilot pod and service account before uninstalling the control plane and chained CNI. Remove the revision label to prevent injection when validating fresh pods. Leave shared Istio CRDs in place unless their ownership and lack of consumers have been verified separately.

```sh
kubectl delete -f "$mesh/pilot-smoke.yaml" --ignore-not-found --wait=true --timeout=120s
kubectl label namespace home-perimeter-mesh-pilot istio.io/rev-
helm uninstall istiod -n istio-system --wait --timeout 3m
helm uninstall istio-cni -n istio-system --wait --timeout 3m
kubectl -n calico-system rollout status daemonset/calico-node --timeout=120s
kubectl apply -f "$mesh/pilot-smoke.yaml"
kubectl -n home-perimeter-mesh-pilot wait --for=condition=Ready \
  pod/perimeter-mesh-smoke --timeout=120s
kubectl -n home-perimeter-mesh-pilot get pod perimeter-mesh-smoke \
  -o jsonpath='{.spec.containers[*].name}{"\n"}{.spec.initContainers[*].name}{"\n"}'
kubectl delete namespace home-perimeter-mesh-pilot --wait=true --timeout=120s
```

The fresh pod should reach Ready with only the `smoke` container. Verify that Calico still owns the original CNI entry, there are no remaining Istio chain entries, and Argo and the household services still pass their health checks. If the CNI uninstall leaves a host configuration entry, preserve the Calico config and resolve Istio's leftover entry before creating more mesh workloads.
