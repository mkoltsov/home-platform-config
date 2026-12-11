# t640 inventory timer

Use the existing user-systemd instance and the locally verified scanner checkout at `~/dev/home-perimeter`. The collector polls inventory every five minutes and uses the existing owner-only pilot state and writer lock. The oneshot has a 40-second start deadline plus five seconds for termination and telemetry cleanup. The other perimeter sources keep their independent policy and cadence.

Create `~/.local/state/home-perimeter/pilot/inventory-router.env` locally with mode `0600` inside the owner-only, backup-excluded pilot directory. Set `GLINET_ROUTER_HOST` to the verified private router IPv4 address, `HOME_PERIMETER_TRUSTED_CIDR` to the confirmed trusted IPv4 subnet, and supply `GLINET_ROUTER_USER` and `GLINET_ROUTER_PASSWORD` from the existing private credentials. Set `GLINET_ROUTER_BASE_URL` only for the already-verified direct LAN endpoint. Keep this credentials file outside both repositories. Do not source the general login shell environment for this unit.

Publish expectations independently of the collector. `expected-sources.json` is the inventory-only example with a 900-second freshness threshold. Use a private copy in the pilot directory. If other sources are already approved and tracked, add the inventory entry to that file while retaining their entries. Invoke the publisher separately from the scanner checkout and point it at the chosen private file.

```sh
python3 -m home_perimeter.publisher expectations \
  --config "$HOME/.local/state/home-perimeter/pilot/expected-sources.json" \
  --textfile-dir "$HOME/.local/state/node-textfile"
```

The existing OTel bootstrap sends spans to local Alloy and samples every third logical API operation, retaining failures separately. The bootstrap writes `automation_job_home-perimeter.prom`; the publisher writes scanner and expectation metrics through the existing node textfile directory. Service Health discovers enabled user timers and reports `microserver_timer_active`, `microserver_timer_overdue`, and `microserver_timer_failing` for `home-perimeter-inventory.timer`. These track scheduler health. Review the independent expected-source, last-complete observation, and coverage metrics for actual inventory freshness. A successful collection can still report partial inventory coverage before device identities are reviewed.

After verifying the router adapter and independent expectations, install both unit files under `~/.config/systemd/user/` and reload the user manager. Start the oneshot manually and verify its journal, the bootstrap outcome, and the inventory timestamps and coverage before enabling the timer. An exit of 75 means a current writer held the lock, so the collector skipped that run. Confirm a timer-triggered run and a second interval after enabling. Review through Service Health and the morning snapshot. This setup does not change alert routing.

To roll back, disable the timer and stop the oneshot, restore the previously reviewed private expectation file and republish it, then remove only these two unit files and reload the user manager. Preserve the owner-only observation database and history.
