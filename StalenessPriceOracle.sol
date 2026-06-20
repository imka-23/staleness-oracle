// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title StalenessPriceOracle
/// @notice Stores authorized price updates and exposes staleness-aware reads.
/// @dev Each feed keeps the newest point and a timestamp-indexed snapshot.
contract StalenessPriceOracle {
    /// @notice Price point written by a feeder.
    struct PricePoint {
        uint192 price;
        uint64 updatedAt;
    }

    /// @notice Per-feed freshness policy.
    struct FeedConfig {
        uint64 maxAge;
        bool exists;
    }

    /// @notice Default feed identifier used by update and read.
    bytes32 public constant DEFAULT_FEED = keccak256('DEFAULT_FEED');
    /// @notice Minimum accepted maxAge in seconds.
    uint64 public constant MIN_MAX_AGE = 1;
    /// @notice Maximum accepted maxAge in seconds.
    uint64 public constant MAX_MAX_AGE = 30 days;
    /// @notice Maximum number of entries in one batch update.
    uint256 public constant MAX_BATCH = 64;

    address public owner;

    mapping(bytes32 => PricePoint) private _latest;
    mapping(bytes32 => FeedConfig) private _feeds;
    mapping(bytes32 => mapping(uint64 => PricePoint)) private _snapshots;
    mapping(address => bool) public isFeeder;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event FeederUpdated(address indexed feeder, bool allowed);
    event FeedConfigured(bytes32 indexed feedId, uint64 maxAge);
    event PriceUpdated(bytes32 indexed feedId, uint192 price, uint64 timestamp, address indexed reporter);
    event BatchUpdated(bytes32 indexed feedId, uint256 count, uint64 newestTimestamp);

    error NotOwner();
    error NotFeeder();
    error ZeroAddress();
    error InvalidPrice();
    error UnknownFeed(bytes32 feedId);
    error InvalidMaxAge(uint64 maxAge);
    error FutureTimestamp(uint64 timestamp);
    error TooOld(uint64 timestamp, uint64 maxAge);
    error NonMonotonic(uint64 timestamp, uint64 current);
    error EmptyBatch();
    error BatchTooLarge(uint256 length);
    error LengthMismatch(uint256 prices, uint256 timestamps);

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    modifier onlyFeeder() {
        if (!isFeeder[msg.sender]) revert NotFeeder();
        _;
    }

    /// @param defaultMaxAge Freshness window for DEFAULT_FEED in seconds.
    constructor(uint64 defaultMaxAge) {
        owner = msg.sender;
        isFeeder[msg.sender] = true;
        emit OwnershipTransferred(address(0), msg.sender);
        emit FeederUpdated(msg.sender, true);
        _configureFeed(DEFAULT_FEED, defaultMaxAge);
    }

    /// @notice Update the default feed.
    function update(uint192 price, uint64 timestamp) external onlyFeeder {
        _write(DEFAULT_FEED, price, timestamp);
    }

    /// @notice Update a named feed.
    function updateFeed(bytes32 feedId, uint192 price, uint64 timestamp) external onlyFeeder {
        _write(feedId, price, timestamp);
    }

    /// @notice Update the default feed from aligned arrays.
    function updateBatch(uint192[] calldata prices, uint64[] calldata timestamps) external onlyFeeder {
        _writeBatch(DEFAULT_FEED, prices, timestamps);
    }

    /// @notice Update a named feed from aligned arrays.
    function updateBatchFeed(bytes32 feedId, uint192[] calldata prices, uint64[] calldata timestamps) external onlyFeeder {
        _writeBatch(feedId, prices, timestamps);
    }

    /// @notice Read the default feed and its staleness flag.
    function read() external view returns (uint192 price, uint64 updatedAt, bool stale) {
        return readFeed(DEFAULT_FEED);
    }

    /// @notice Read a named feed and its staleness flag.
    function readFeed(bytes32 feedId) public view returns (uint192 price, uint64 updatedAt, bool stale) {
        FeedConfig memory config = _feeds[feedId];
        if (!config.exists) revert UnknownFeed(feedId);
        PricePoint memory point = _latest[feedId];
        price = point.price;
        updatedAt = point.updatedAt;
        stale = point.updatedAt == 0 || block.timestamp - point.updatedAt > config.maxAge;
    }

    /// @notice Return the newest point without a staleness decision.
    function latest(bytes32 feedId) external view returns (PricePoint memory) {
        if (!_feeds[feedId].exists) revert UnknownFeed(feedId);
        return _latest[feedId];
    }

    /// @notice Return the snapshot stored for an exact timestamp.
    function snapshotAt(bytes32 feedId, uint64 timestamp) external view returns (PricePoint memory) {
        if (!_feeds[feedId].exists) revert UnknownFeed(feedId);
        return _snapshots[feedId][timestamp];
    }

    /// @notice Return the configured freshness window.
    function feedConfig(bytes32 feedId) external view returns (FeedConfig memory) {
        FeedConfig memory config = _feeds[feedId];
        if (!config.exists) revert UnknownFeed(feedId);
        return config;
    }

    /// @notice Toggle a feeder.
    function setFeeder(address feeder, bool allowed) external onlyOwner {
        if (feeder == address(0)) revert ZeroAddress();
        isFeeder[feeder] = allowed;
        emit FeederUpdated(feeder, allowed);
    }

    /// @notice Create or update a feed freshness policy.
    function configureFeed(bytes32 feedId, uint64 maxAge) external onlyOwner {
        _configureFeed(feedId, maxAge);
    }

    /// @notice Transfer ownership.
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        address previous = owner;
        owner = newOwner;
        emit OwnershipTransferred(previous, newOwner);
    }

    function _writeBatch(bytes32 feedId, uint192[] calldata prices, uint64[] calldata timestamps) internal {
        uint256 length = prices.length;
        if (length == 0) revert EmptyBatch();
        if (length > MAX_BATCH) revert BatchTooLarge(length);
        if (length != timestamps.length) revert LengthMismatch(length, timestamps.length);
        for (uint256 i = 0; i < length; i++) {
            _write(feedId, prices[i], timestamps[i]);
        }
        emit BatchUpdated(feedId, length, timestamps[length - 1]);
    }

    function _write(bytes32 feedId, uint192 price, uint64 timestamp) internal {
        if (price == 0) revert InvalidPrice();
        FeedConfig memory config = _feeds[feedId];
        if (!config.exists) revert UnknownFeed(feedId);
        if (timestamp > block.timestamp) revert FutureTimestamp(timestamp);
        if (block.timestamp - timestamp > config.maxAge) revert TooOld(timestamp, config.maxAge);
        uint64 current = _latest[feedId].updatedAt;
        if (timestamp < current) revert NonMonotonic(timestamp, current);
        PricePoint memory point = PricePoint(price, timestamp);
        _latest[feedId] = point;
        _snapshots[feedId][timestamp] = point;
        emit PriceUpdated(feedId, price, timestamp, msg.sender);
    }

    function _configureFeed(bytes32 feedId, uint64 maxAge) internal {
        if (maxAge < MIN_MAX_AGE || maxAge > MAX_MAX_AGE) revert InvalidMaxAge(maxAge);
        _feeds[feedId] = FeedConfig(maxAge, true);
        emit FeedConfigured(feedId, maxAge);
    }
}
