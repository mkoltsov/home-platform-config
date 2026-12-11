"""Check that the pinned provider supports the fields relied on by this module."""

import json
from pathlib import Path
import sys


schema = json.loads(Path(sys.argv[1]).read_text())["provider_schemas"]
provider = next(value for name, value in schema.items() if name.endswith("/grafana/grafana"))
resources = provider["resource_schemas"]
for name in ("grafana_dashboard", "grafana_folder", "grafana_rule_group"):
    if name not in resources:
        raise SystemExit(f"Provider does not expose {name}")
rule = resources["grafana_rule_group"]["block"]["block_types"]["rule"]["block"]
if "is_paused" not in rule["attributes"]:
    raise SystemExit("Provider does not support paused rules")
routing = rule["block_types"]["notification_settings"]["block"]["attributes"]
if "contact_point" not in routing:
    raise SystemExit("Provider does not support rule-scoped routing")
print("Pinned Grafana provider schema passed")
