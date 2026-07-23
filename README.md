# staleness-oracle

Staleness-aware price oracle for one default feed plus named feeds.

## Problem
- Consumers need a price and a freshness verdict without extra calls.
- A stored price can be present but too old for a feed policy.
- Feed policy and snapshots are keyed by `bytes32` feed id.

## Behavior
- `update(price, timestamp)` writes the default feed.
- `updateFeed(feedId, price, timestamp)` writes a named feed.
- `read()` returns `(price, updatedAt, stale)` for the default feed.
- `readFeed(feedId)` returns the same tuple for a named feed.
- Timestamps must be monotonic and within the feed's max age.
- Snapshots are stored by `(feedId, timestamp)` for exact lookups.
- Batch updates are capped at 64 entries with aligned arrays.
- Feed windows range from 1 second to 30 days.

## Usage
```solidity
StalenessPriceOracle oracle = new StalenessPriceOracle(5 minutes);
oracle.update(2500e8, uint64(block.timestamp));
(uint192 price, uint64 updatedAt, bool stale) = oracle.read();
```

Admin calls:
```solidity
oracle.configureFeed(keccak256('ETH/USD'), 2 minutes);
oracle.setFeeder(address(0xBEEF), true);
```

## Caveats
- Authorized feeders are trusted; external signatures are not checked.
- An update older than the feed window is rejected, not stored.
- Zero prices are rejected so missing data stays distinct.
- Reusing a timestamp overwrites that snapshot only.

## Checks
```sh
solc --bin --abi StalenessPriceOracle.sol
python3 scripts/export_abi.py
```
