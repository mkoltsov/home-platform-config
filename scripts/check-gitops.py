"""Verify the rendered first deployment and the scope of its Argo project."""

import json
from pathlib import Path
import re
import sys


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def documents(path):
    return [json.loads(line) for line in Path(path).read_text().splitlines() if line.strip()]


repository = "https://github.com/mkoltsov/home-platform-config.git"
namespace = "home-perimeter"
image_repository = "ghcr.io/mkoltsov/home-perimeter"
actual, enabled_fixture, bootstrap = map(documents, sys.argv[1:4])
actual_digest, fixture_digest = sys.argv[4:]
for records, expected_digest in ((actual, actual_digest), (enabled_fixture, fixture_digest)):
    manifests = {item["kind"]: item for item in records}
    allowed = {"ServiceAccount", "NetworkPolicy", "Deployment"}
    require(set(manifests) <= allowed and len(manifests) == len(records), "Unexpected or duplicate chart resource")
    require({"ServiceAccount", "NetworkPolicy"} <= set(manifests), "Missing namespace controls")
    require(manifests["ServiceAccount"]["automountServiceAccountToken"] is False, "Token automount is enabled")
    require("imagePullSecrets" not in manifests["ServiceAccount"], "Public GHCR pulls require no account pull secret")
    policy = manifests["NetworkPolicy"]["spec"]
    require(policy["podSelector"] == {} and set(policy["policyTypes"]) == {"Ingress", "Egress"},
            "NetworkPolicy must select the whole namespace and cover both directions")
    require(policy["ingress"] == policy["egress"] == [], "NetworkPolicy should deny both directions")
    require(("Deployment" in manifests) == bool(expected_digest), "Deployment must match the configured image digest")
    if not expected_digest:
        continue
    deployment = manifests["Deployment"]["spec"]
    require(deployment["replicas"] == 1, "Only one replica is approved for this workload")
    template = deployment["template"]
    require(template["metadata"]["annotations"]["sidecar.istio.io/inject"] == "false",
            "The mesh requires a later review")
    pod = template["spec"]
    require(not any(pod.get(key) for key in ("hostNetwork", "hostIPC", "hostPID", "volumes", "initContainers")),
            "Host access, writable mounts and sidecars require separate review")
    require(pod["serviceAccountName"] == "home-perimeter" and pod["automountServiceAccountToken"] is False,
            "Wrong service identity")
    require("imagePullSecrets" not in pod, "Public GHCR pulls require no pod pull secret")
    security = pod["securityContext"]
    require(security["runAsNonRoot"] and security["runAsUser"] > 0 and security["runAsGroup"] > 0
            and security["seccompProfile"] == {"type": "RuntimeDefault"}, "Unsafe pod security context")
    require(len(pod["containers"]) == 1, "Expected just the application container")
    container = pod["containers"][0]
    require(re.fullmatch(r"sha256:[a-f0-9]{64}", expected_digest)
            and container["image"] == f"{image_repository}@{expected_digest}",
            "Image must use the configured immutable digest")
    require(container["imagePullPolicy"] == "Always", "Expected a fresh registry identity check on startup")
    require(container["securityContext"] == {"allowPrivilegeEscalation": False, "readOnlyRootFilesystem": True,
                                             "capabilities": {"drop": ["ALL"]}}, "Unsafe container security context")
    require(container["env"] == [{"name": "OTEL_SERVICE_NAME", "value": "home-perimeter"}],
            "Unexpected runtime environment variables")
    require(not any(container.get(key) for key in ("envFrom", "volumeMounts", "command", "args")),
            "Unexpected runtime override or mount")
    require(all(not port.get("hostPort") for port in container["ports"]), "Host ports are disallowed")
    for probe, path in (("startupProbe", "/readyz"), ("readinessProbe", "/readyz"), ("livenessProbe", "/healthz")):
        require(container[probe]["httpGet"] == {"port": "http", "path": path}, f"Wrong {probe}")
    for setting in ("requests", "limits"):
        require(set(container["resources"][setting]) == {"cpu", "memory", "ephemeral-storage"},
                f"Incomplete resource {setting}")

kinds = {item["kind"]: item for item in bootstrap}
require(len(bootstrap) == 3 and set(kinds) == {"Namespace", "AppProject", "Application"},
        "Unexpected cluster bootstrap resources")
namespace_data = kinds["Namespace"]["metadata"]
require(namespace_data["name"] == namespace
        and namespace_data["labels"]["pod-security.kubernetes.io/enforce"] == "restricted", "Namespace is unrestricted")
project = kinds["AppProject"]["spec"]
destination = {"server": "https://kubernetes.default.svc", "namespace": namespace}
require(project["sourceRepos"] == [repository] and project["destinations"] == [destination]
        and project["clusterResourceWhitelist"] == [] and len(project["namespaceResourceWhitelist"]) == 3
        and {(item["group"], item["kind"]) for item in project["namespaceResourceWhitelist"]}
        == {("", "ServiceAccount"), ("apps", "Deployment"), ("networking.k8s.io", "NetworkPolicy")},
        "Argo project authority is wider than expected")
application = kinds["Application"]["spec"]
require(application["destination"] == destination and application["project"] == namespace
        and "syncPolicy" not in application, "Unexpected reconciliation policy")
require(application["source"] == {"repoURL": repository, "targetRevision": "main", "path": "charts/home-perimeter",
                                  "helm": {"valueFiles": ["values-t640.yaml"]}},
        "Wrong Argo Helm source or unexpected Helm overrides")
print("Rendered chart, restricted workload and Argo scope passed")
