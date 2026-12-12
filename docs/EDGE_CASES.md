# Edge cases

- A timestamp equal to `block.timestamp` is accepted.
- A timestamp in the future reverts with `FutureTimestamp`.
- A timestamp older than the feed window reverts with `TooOld`.
- A non-monotonic timestamp reverts with `NonMonotonic`.
- Batch arrays with different lengths revert with `LengthMismatch`.
- An empty batch reverts with `EmptyBatch`.
- More than 64 entries reverts with `BatchTooLarge`.
- An unknown feed reverts on read and write paths.
- A zero price reverts with `InvalidPrice`.
- Reusing a timestamp overwrites that exact snapshot only.
