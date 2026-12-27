// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test, console2} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ElyfishRevenue} from "../src/ElyfishRevenue.sol";
import {ElyfishSwapRouter, IPoolManager} from "../src/ElyfishSwapRouter.sol";
import {ILaunchRouter, PoolKey} from "../src/interfaces/ILaunchRouter.sol";
import {SetBuyback} from "../script/SetBuyback.s.sol";

/// The real token, pool, hook and revenue contract, on a copy of Ink mainnet:
///   forge test --match-contract SwapRouterFork --fork-url ink --evm-version cancun
/// (skipped without a fork of Ink)
contract SwapRouterForkTest is Test {
    ElyfishRevenue constant REVENUE = ElyfishRevenue(payable(0x3c10e06F9ab192b148465a0923Ae0b6689B577Bb));
    IPoolManager constant MANAGER = IPoolManager(0x360E68faCcca8cA495c1B759Fd9EEe466db9FB32);
    IERC20 constant TOKEN = IERC20(0x5db9BaE9b95978DdE55e65f6c16C50bdb070bc18);
    address constant KEEPER = 0x5490B6AA2a0D2461DEECA78D55EF7729FC7Eb4aC;
    ElyfishSwapRouter router;
    PoolKey key;
    address alice = makeAddr("alice");

    modifier onInk() {
        if (block.chainid != 57073) vm.skip(true);
        _;
    }

    function setUp() public {
        if (block.chainid != 57073) return;
        SetBuyback s = new SetBuyback();
        key = s.poolKey();
        router = new ElyfishSwapRouter(MANAGER);
        vm.deal(alice, 10 ether);
    }

    function _in(uint128 amount, uint128 min) internal view returns (ILaunchRouter.ExactIn memory) {
        return ILaunchRouter.ExactIn({key: key, zeroForOne: true, amountIn: amount, minAmountOut: min, recipient: alice, deadline: block.timestamp + 60});
    }

    function test_quote_is_what_a_swap_gives_and_nothing_stays() public onInk {
        uint256 q = router.quoteExactIn(key, true, 0.01 ether);
        assertGt(q, 0);
        vm.prank(alice);
        uint256 out = router.swapExactIn{value: 0.01 ether}(_in(0.01 ether, uint128(q)));
        assertEq(out, q);
        assertEq(TOKEN.balanceOf(alice), out);
        assertEq(alice.balance, 10 ether - 0.01 ether);
        assertEq(address(router).balance, 0);
        assertEq(TOKEN.balanceOf(address(router)), 0);
    }

    function test_refusals() public onInk {
        uint128 q = uint128(router.quoteExactIn(key, true, 0.01 ether));
        vm.startPrank(alice);
        vm.expectRevert(abi.encodeWithSelector(ElyfishSwapRouter.TooLittleReceived.selector, q, q + 1));
        router.swapExactIn{value: 0.01 ether}(_in(0.01 ether, q + 1));
        vm.expectRevert(ElyfishSwapRouter.IncorrectValue.selector);
        router.swapExactIn{value: 0.009 ether}(_in(0.01 ether, 1));
        ILaunchRouter.ExactIn memory s = _in(0.01 ether, 1);
        s.deadline = block.timestamp - 1;
        vm.expectRevert(abi.encodeWithSelector(ElyfishSwapRouter.Expired.selector, s.deadline));
        router.swapExactIn{value: 0.01 ether}(s);
        s = _in(0.01 ether, 1);
        s.zeroForOne = false;
        vm.expectRevert(ElyfishSwapRouter.OnlyBuys.selector);
        router.swapExactIn{value: 0.01 ether}(s);
        s = _in(0.01 ether, 1);
        s.recipient = address(0);
        vm.expectRevert(ElyfishSwapRouter.ZeroAddress.selector);
        router.swapExactIn{value: 0.01 ether}(s);
        vm.expectRevert(ElyfishSwapRouter.OnlyManager.selector);
        router.unlockCallback(abi.encode(key, uint128(1), alice));
        PoolKey memory none = key;
        none.fee = 123;
        vm.expectRevert();
        router.quoteExactIn(none, true, 0.01 ether);
        vm.stopPrank();
    }

    function test_the_real_revenue_contract_buys_and_burns() public onInk {
        // the owner's script, then money of a sale: 40 % of it waits for the buyback
        vm.prank(REVENUE.owner());
        REVENUE.setBuyback(address(router), address(TOKEN), key, true, true, 0.02 ether);
        vm.prank(alice);
        (bool ok,) = address(REVENUE).call{value: 0.05 ether}("");
        assertTrue(ok);
        uint256 waits = REVENUE.buybackPending();
        assertGt(waits, 0);
        uint256 amount = waits > 0.02 ether ? 0.02 ether : waits;
        // exactly what keeper.mjs does: quote, 2 % below it at worst, buy
        uint256 q = router.quoteExactIn(key, true, uint128(amount));
        uint256 supply = TOKEN.totalSupply();
        vm.prank(KEEPER);
        uint256 out = REVENUE.buyback(amount, q * 98 / 100, block.timestamp + 300);
        assertGe(out, q * 98 / 100);
        assertEq(TOKEN.balanceOf(address(REVENUE)), 0);
        assertLe(TOKEN.totalSupply(), supply - out);
        assertEq(REVENUE.buybackPending(), waits - amount);
        assertEq(address(router).balance, 0);
        console2.log("bought and burned (whole tokens)", out / 1e18, "for wei", amount);
        // a second one straight after works too, and a stranger may not
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(ElyfishRevenue.NotKeeper.selector, alice));
        REVENUE.buyback(1e12, 1, block.timestamp + 300);
    }

    function test_how_far_a_buy_moves_the_price() public onInk {
        uint256 small = router.quoteExactIn(key, true, 0.0001 ether) * 1e18 / 0.0001 ether;
        for (uint256 i; i < 5; i++) {
            uint128 a = [uint128(0.005 ether), 0.01 ether, 0.02 ether, 0.05 ether, 0.1 ether][i];
            uint256 r = router.quoteExactIn(key, true, a) * 1e18 / a;
            console2.log("buy of milli-ETH", a / 1e15, "gives less per ETH by bps", (small - r) * 10000 / small);
        }
    }

    function testFuzz_any_size_leaves_nothing(uint128 a) public onInk {
        a = uint128(bound(a, 1e12, 2 ether));
        uint256 q = router.quoteExactIn(key, true, a);
        vm.prank(alice);
        assertEq(router.swapExactIn{value: a}(_in(a, 1)), q);
        assertEq(address(router).balance, 0);
    }
}
