// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {MockPriceFeed} from "../src/testnet/MockPriceFeed.sol";

/// the testnet feed: who may move the price, and `fresh` keeping an old price from reading as stale
contract MockPriceFeedTest is Test {
    MockPriceFeed feed;
    address owner = address(0xA11CE);
    address keeper = address(0xBEEF);

    function setUp() public {
        vm.warp(1_000_000);
        feed = new MockPriceFeed(owner, 8, 1679e8, "ETH / USD (testnet mock)");
    }

    function test_owner_and_updater_move_the_price_nobody_else() public {
        vm.prank(owner);
        feed.setAnswer(1700e8);
        vm.expectRevert(MockPriceFeed.NotAllowed.selector);
        vm.prank(keeper);
        feed.setAnswer(1800e8);
        vm.prank(owner);
        feed.setUpdater(keeper);
        vm.prank(keeper);
        feed.setAnswer(1800e8);
        (, int256 a,,,) = feed.latestRoundData();
        assertEq(a, 1800e8);
        vm.expectRevert();
        vm.prank(keeper);
        feed.setUpdater(keeper);   // (only the owner names the updater)
    }

    function test_fresh_reads_as_now_and_off_shows_the_real_time() public {
        vm.warp(block.timestamp + 30 days);
        (,,, uint256 at,) = feed.latestRoundData();
        assertEq(at, 1_000_000);
        vm.prank(owner);
        feed.setFresh(true);
        (,,, at,) = feed.latestRoundData();
        assertEq(at, block.timestamp);
        assertEq(feed.setAt(), 1_000_000);
        vm.expectRevert();
        feed.setFresh(false);   // (not the owner)
    }
}
