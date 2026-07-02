# Gas and storage notes

The oracle keeps four storage maps: latest points, feed policies, timestamp snapshots, and feeder flags.

## Layout
| Mapping | Key | Value | Purpose |
| --- | --- | --- | --- |
| `_latest` | `bytes32` feed id | `PricePoint` | Newest point per feed |
| `_feeds` | `bytes32` feed id | `FeedConfig` | Freshness window and existence |
| `_snapshots` | `bytes32`, `uint64` | `PricePoint` | Exact timestamp history |
| `isFeeder` | `address` | `bool` | Authorized reporter flag |

## Write path
- `update` writes the default feed and stores both latest and snapshot.
- `updateBatch` loops up to `MAX_BATCH` writes and emits one summary event.
- Reusing a timestamp overwrites that snapshot entry.
- Rejecting stale or future timestamps keeps the latest point monotonic.

## Read path
- `readFeed` loads one policy and one latest point.
- `snapshotAt` loads one timestamp entry.
- `feedConfig` and `latest` are thin view helpers.

## Bounds
- `MAX_BATCH` is 64 to keep loops bounded.
- `MIN_MAX_AGE` is 1 second; `MAX_MAX_AGE` is 30 days.
- Price zero is reserved as invalid input.
