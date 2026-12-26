// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Script, console} from "forge-std/Script.sol";
import {ElyfishVip} from "../src/ElyfishVip.sol";
import {ElyfishPetEggs} from "../src/ElyfishPetEggs.sol";
import {ElyfishSkins} from "../src/ElyfishSkins.sol";
import {ElyfishRevenue} from "../src/ElyfishRevenue.sol";
import {AggregatorV3Interface} from "../src/interfaces/AggregatorV3Interface.sol";

/// Points VIP, pet eggs and skins on Ink mainnet at Chainlink's ETH / USD feed (heartbeat 1 hour, deviation 0.1 %).
/// Sent by the owner of ElyfishRevenue, through its `exec`. A price older than 3 hours stops sales.
///
///   forge script script/SetPriceFeed.s.sol --rpc-url ink --sender 0x<owner> --evm-version cancun \
///     --keystore <file> [--broadcast --slow]
contract SetPriceFeed is Script {
    address internal constant CHAINLINK_ETH_USD = 0x963d5d3aD2Dfd3fe759d376fF62A0963176DBdF5;
    uint256 internal constant STALENESS = 3 hours;

    ElyfishRevenue internal constant REVENUE = ElyfishRevenue(payable(0x3c10e06F9ab192b148465a0923Ae0b6689B577Bb));
    address internal constant SKINS = 0xeEfB3B129EB0d4a0842b44e21A42BCCd00A9761B;
    address internal constant VIP = 0xFf4493275B34ACD4c843Ae49aa9807116F421ff3;
    address internal constant EGGS = 0x35254168d2Ca0d7734273175C5AAc455cac47725;

    error WrongChain(uint256 id);
    error BadFeed(int256 answer, uint256 updatedAt);
    error NotSet(address target);

    function run() external {
        if (block.chainid != 57_073) revert WrongChain(block.chainid);
        AggregatorV3Interface feed = AggregatorV3Interface(CHAINLINK_ETH_USD);
        (, int256 answer,, uint256 updatedAt,) = feed.latestRoundData();
        if (feed.decimals() != 8 || answer < 100e8 || answer > 100_000e8 || updatedAt + STALENESS < block.timestamp) revert BadFeed(answer, updatedAt);

        address[3] memory paid = [SKINS, VIP, EGGS];
        vm.startBroadcast();
        for (uint256 i = 0; i < 3; i++) REVENUE.exec(paid[i], abi.encodeCall(ElyfishVip.setPriceFeed, (CHAINLINK_ETH_USD, STALENESS)));
        vm.stopBroadcast();

        for (uint256 i = 0; i < 3; i++) if (address(ElyfishVip(paid[i]).priceFeed()) != CHAINLINK_ETH_USD || ElyfishVip(paid[i]).maxStaleness() != STALENESS) revert NotSet(paid[i]);
        console.log("ETH / USD (8 decimals):", uint256(answer));
        console.log("VIP, 30 days (wei):    ", ElyfishVip(VIP).quote(1));
        console.log("10 eggs (wei):         ", ElyfishPetEggs(EGGS).quote(1));
    }
}
