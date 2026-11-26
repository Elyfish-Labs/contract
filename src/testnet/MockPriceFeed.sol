// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {AggregatorV3Interface} from "../interfaces/AggregatorV3Interface.sol";

/// @title A stand-in ETH / USD feed for testnets that have no Chainlink feed (Robinhood Chain testnet)
/// @notice Same interface as a Chainlink feed; its owner (or the updater it names, e.g. the keeper) moves the price.
/// With `fresh` on, every answer reads as given this very block, so the paid contracts' staleness check never pauses a
/// testnet whose price nobody has moved for a while (the owner, 2026-11-26: minting kept stopping with "the price feed
/// is out of date"). Never use it on mainnet: point the paid contracts at the real Chainlink feed there (setPriceFeed).
contract MockPriceFeed is AggregatorV3Interface, Ownable {
    uint8 public immutable override decimals;
    string public override description;
    uint80 private _round;
    int256 private _answer;
    uint256 private _updatedAt;
    /// @notice every answer reads as given now (a testnet that should never pause on an old price)
    bool public fresh;
    /// @notice besides the owner, the one address that may move the price (address(0): none)
    address public updater;

    event FreshSet(bool fresh);
    event UpdaterSet(address updater);

    error NotAllowed();

    constructor(address owner_, uint8 decimals_, int256 answer_, string memory description_) Ownable(owner_) {
        decimals = decimals_;
        description = description_;
        _set(answer_);
    }

    function version() external pure override returns (uint256) {
        return 1;
    }

    /// @notice a new price, now (the owner or the updater)
    function setAnswer(int256 answer_) external {
        if (msg.sender != owner() && msg.sender != updater) revert NotAllowed();
        _set(answer_);
    }

    /// @notice report every answer as fresh (on) or with the time it was really set (off)
    function setFresh(bool on) external onlyOwner {
        fresh = on;
        emit FreshSet(on);
    }

    /// @notice the one address besides the owner that may move the price (address(0): none)
    function setUpdater(address who) external onlyOwner {
        updater = who;
        emit UpdaterSet(who);
    }

    function getRoundData(uint80 roundId)
        external
        view
        override
        returns (uint80, int256, uint256, uint256, uint80)
    {
        require(roundId == _round, "only the latest round");
        uint256 at = _at();
        return (_round, _answer, at, at, _round);
    }

    function latestRoundData() external view override returns (uint80, int256, uint256, uint256, uint80) {
        uint256 at = _at();
        return (_round, _answer, at, at, _round);
    }

    /// @notice when the price was really set (latestRoundData shows now instead while `fresh` is on)
    function setAt() external view returns (uint256) {
        return _updatedAt;
    }

    function _at() private view returns (uint256) {
        return fresh ? block.timestamp : _updatedAt;
    }

    function _set(int256 answer_) private {
        _round += 1;
        _answer = answer_;
        _updatedAt = block.timestamp;
    }
}
