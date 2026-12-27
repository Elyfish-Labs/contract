// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Script, console2} from "forge-std/Script.sol";
import {ElyfishRevenue} from "../src/ElyfishRevenue.sol";
import {ElyfishSwapRouter, IPoolManager} from "../src/ElyfishSwapRouter.sol";
import {PoolKey} from "../src/interfaces/ILaunchRouter.sol";

/// @notice The game token is live: deploys ElyfishSwapRouter and points ElyfishRevenue's buyback at the token's ETH pool
/// on Uniswap v4 (Ink mainnet). Run by the revenue contract's owner (the Deployer wallet); two transactions.
///   forge script script/SetBuyback.s.sol --rpc-url ink --evm-version cancun --broadcast --interactives 1 --sender <owner>
contract SetBuyback is Script {
    ElyfishRevenue constant REVENUE = ElyfishRevenue(payable(0x3c10e06F9ab192b148465a0923Ae0b6689B577Bb));
    IPoolManager constant MANAGER = IPoolManager(0x360E68faCcca8cA495c1B759Fd9EEe466db9FB32);
    address constant TOKEN = 0x5db9BaE9b95978DdE55e65f6c16C50bdb070bc18;
    /// the most ETH one buyback may spend: the pool is small, a bigger buy would move its price too far
    uint256 constant MAX_BUYBACK = 0.02 ether;

    function poolKey() public pure returns (PoolKey memory) {
        return PoolKey({currency0: address(0), currency1: TOKEN, fee: 0, tickSpacing: 60, hooks: 0xCc3481b6Dbae518fb710447F8b0c6E67302F3ffF});
    }

    function run() external returns (ElyfishSwapRouter router) {
        require(block.chainid == 57073, "Ink mainnet only");
        // (the pool the token's launch made: its id is the hash of its key)
        require(keccak256(abi.encode(poolKey())) == 0xb99caadf15548ddb0b4829d27560064db79a7c321bdf81a61fbc5061800c9c00, "not the launch pool");
        vm.startBroadcast();
        router = new ElyfishSwapRouter(MANAGER);
        REVENUE.setBuyback(address(router), TOKEN, poolKey(), true, true, MAX_BUYBACK);
        vm.stopBroadcast();
        require(address(REVENUE.router()) == address(router) && REVENUE.token() == TOKEN, "not set");
        console2.log("ElyfishSwapRouter", address(router));
    }
}
