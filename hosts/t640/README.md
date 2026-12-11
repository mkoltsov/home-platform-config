# Manual host pilot

The staged expectation file disables every source. After authorizing a source and its cadence, place a reviewed copy in an owner-only host directory and set the maximum age in seconds under `sources`. Start by choosing freshness limits for the approved manual observations. An unscheduled pilot can leave all expected sources disabled. Keep policies, supervised imports, SQLite and per-device observations in the private host directory.

With the approved scanner commit installed in an isolated directory, invoke the monitor's two independent publisher modes manually. The expectation writer owns `home_perimeter_source_expected` and `home_perimeter_source_max_age_seconds`; the aggregate writer owns finding counts and scanner timestamps. Both write through the existing node textfile directory. Follow the scanner repository's CLI and fixture instructions. Keep fixtures out of the production scraper directory.

Use the existing Alloy and OTel configuration. The scanner's first supervised run consumes normalized imports, so it makes no collection API calls. Set `OTEL_SERVICE_NAME=home-perimeter` for subsequent approved collectors and use the existing every-third-call sampling wrapper with failures retained. An unavailable source preserves the last complete timestamp and prior findings. Report stale, failed, missing, and deliberately disabled sources separately.
