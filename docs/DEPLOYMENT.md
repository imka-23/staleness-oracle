# Deployment checklist

1. Compile with `solc 0.8.20` or newer.
2. Run `solc --bin --abi StalenessPriceOracle.sol`.
3. Export artifacts with `python3 scripts/export_abi.py`.
4. Deploy with a default freshness window between 1 second and 30 days.
5. Confirm the deployer is the initial owner and feeder.
6. Add production feeders with `setFeeder`.
7. Configure named feeds with `configureFeed`.
8. Send one test update and confirm `read()` returns `stale == false`.
9. Wait past the window and confirm `stale == true`.
10. Transfer ownership to the operations address when ready.

## Post-deploy checks
- `owner()` matches the intended admin.
- `isFeeder(reporter)` is true for every reporter.
- `feedConfig(DEFAULT_FEED)` shows the expected window.
- A snapshot lookup returns the update timestamp.
