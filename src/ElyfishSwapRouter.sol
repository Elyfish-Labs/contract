// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ILaunchRouter, PoolKey} from "./interfaces/ILaunchRouter.sol";

/// @notice the parts of Uniswap v4's PoolManager a swap uses. A delta packs two int128: currency0's in the upper half
/// (negative: owed to the pool), currency1's in the lower (positive: owed by the pool).
interface IPoolManager {
    struct SwapParams {
        bool zeroForOne;
        int256 amountSpecified;
        uint160 sqrtPriceLimitX96;
    }

    function unlock(bytes calldata data) external returns (bytes memory);
    function swap(PoolKey memory key, SwapParams memory params, bytes calldata hookData) external returns (int256 delta);
    function settle() external payable returns (uint256 paid);
    function take(address currency, address to, uint256 amount) external;
}

/// @title Elyfish swap router: ETH in, token out, straight through Uniswap v4
/// @notice ElyfishRevenue buys the game token through a router that has `swapExactIn` and `quoteExactIn`
/// (ILaunchRouter). This one gives it those two over Uniswap v4's own PoolManager, for any pool of native ETH against a
/// token, with or without a hook. It has no owner, no settings and no storage, takes no fee and keeps nothing: what a
/// swap pays goes into the pool and what it buys goes to the recipient, in one transaction, or all of it reverts.
/// Anyone may use it.
contract ElyfishSwapRouter is ILaunchRouter {
    IPoolManager public immutable manager;

    /// one above v4's lowest price: no price limit on a buy (the minimum output is the limit)
    uint160 private constant LOWEST = 4295128740;

    error ZeroAddress();
    error Expired(uint256 deadline);
    error IncorrectValue();
    error OnlyBuys();
    error OnlyManager();
    error PartialFill();
    error TooLittleReceived(uint256 amountOut, uint256 minAmountOut);
    /// @notice how a quote comes back out of a swap that is then undone
    error Quote(uint256 amountOut);
    error QuoteFailed(bytes reason);

    constructor(IPoolManager manager_) {
        if (address(manager_).code.length == 0) revert ZeroAddress();
        manager = manager_;
    }

    /// @notice buy `key`'s token with exactly `amountIn` ETH (sent as the value); it goes to `recipient`
    function swapExactIn(ExactIn calldata s) external payable returns (uint256 amountOut) {
        if (block.timestamp > s.deadline) revert Expired(s.deadline);
        if (s.recipient == address(0)) revert ZeroAddress();
        if (s.amountIn == 0 || msg.value != s.amountIn) revert IncorrectValue();
        _onlyBuys(s.key, s.zeroForOne);
        amountOut = abi.decode(manager.unlock(abi.encode(s.key, s.amountIn, s.recipient)), (uint256));
        if (amountOut < s.minAmountOut) revert TooLittleReceived(amountOut, s.minAmountOut);
    }

    /// @notice what a buy would give right now: the swap is made and undone. Call it off chain (eth_call).
    function quoteExactIn(PoolKey calldata key, bool zeroForOne, uint128 amountIn) external returns (uint256) {
        _onlyBuys(key, zeroForOne);
        try manager.unlock(abi.encode(key, amountIn, address(0))) {
            revert QuoteFailed("");
        } catch (bytes memory reason) {
            // (Quote(uint256): its four bytes, then the amount)
            if (reason.length != 36 || bytes4(reason) != Quote.selector) revert QuoteFailed(reason);
            uint256 out;
            assembly ("memory-safe") {
                out := mload(add(reason, 36))
            }
            return out;
        }
    }

    /// @notice the pool manager calls back here while it is unlocked by one of the two functions above
    function unlockCallback(bytes calldata data) external returns (bytes memory) {
        if (msg.sender != address(manager)) revert OnlyManager();
        (PoolKey memory key, uint128 amountIn, address recipient) = abi.decode(data, (PoolKey, uint128, address));
        int256 delta = manager.swap(key, IPoolManager.SwapParams({zeroForOne: true, amountSpecified: -int256(uint256(amountIn)), sqrtPriceLimitX96: LOWEST}), "");
        // (the two halves of a delta)
        // forge-lint: disable-next-line(unsafe-typecast)
        int128 paid = int128(delta >> 128);
        // forge-lint: disable-next-line(unsafe-typecast)
        int128 got = int128(delta);
        // the pool must take all of it and give something: anything else is undone
        if (int256(paid) != -int256(uint256(amountIn)) || got <= 0) revert PartialFill();
        // forge-lint: disable-next-line(unsafe-typecast)
        uint256 out = uint256(uint128(got));
        if (recipient == address(0)) revert Quote(out);
        manager.settle{value: amountIn}();
        manager.take(key.currency1, recipient, out);
        return abi.encode(out);
    }

    /// native ETH is always currency0 (the zero address sorts first), so a buy is always zeroForOne
    function _onlyBuys(PoolKey calldata key, bool zeroForOne) private pure {
        if (!zeroForOne || key.currency0 != address(0) || key.currency1 == address(0)) revert OnlyBuys();
    }
}
