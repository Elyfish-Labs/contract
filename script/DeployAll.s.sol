// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Script, console} from "forge-std/Script.sol";
import {ElyfishSkins} from "../src/ElyfishSkins.sol";
import {ElyfishVip} from "../src/ElyfishVip.sol";
import {ElyfishPetEggs} from "../src/ElyfishPetEggs.sol";
import {ElyfishTradingPost} from "../src/ElyfishTradingPost.sol";
import {ElyfishRevenue} from "../src/ElyfishRevenue.sol";
import {MockLaunchToken} from "../src/testnet/MockLaunchToken.sol";
import {MockLaunchRouter} from "../src/testnet/MockLaunchRouter.sol";
import {PoolKey} from "../src/interfaces/ILaunchRouter.sol";

/// Everything Elyfish has on Ink Sepolia (chain 763373) in one run: the four paid contracts, the stand-in game token and
/// its router, and the revenue split that owns the four. Refuses any other chain: mainnet goes step by step with the
/// scripts beside this one (a real token, a real router, a hardware or multisig owner).
///
/// The key is never in a file, the environment or the shell's history: forge asks for it (--interactives 1), or reads an
/// encrypted keystore (--account <name>).
///
///   forge script script/DeployAll.s.sol --rpc-url ink_sepolia --sender 0x<deployer> --interactives 1            (a try)
///   … --broadcast --verify --verifier blockscout --verifier-url https://explorer-sepolia.inkonchain.com/api/    (real)
///
///   SIGNER, KEEPER, PLATFORM, COMMUNITY   the game server's listing signer, the keeper, the two wallets (default: today's)
///   FEED, STALENESS   the ETH / USD feed (RedStone on Ink Sepolia) and the oldest answer accepted (7 days)
///   MAX_BUYBACK       the most ETH one buyback spends (0.03)
contract DeployAll is Script {
    uint256 internal constant INK_SEPOLIA = 763_373;
    address internal constant REDSTONE_ETH_USD = 0xb4fe9028A4D4D8B3d00e52341F2BB0798860532C;

    struct Deployed {
        ElyfishSkins skins;
        ElyfishVip vip;
        ElyfishPetEggs eggs;
        ElyfishTradingPost post;
        ElyfishRevenue revenue;
        MockLaunchToken token;
        MockLaunchRouter router;
    }

    error WrongChain(uint256 id);

    function run() external returns (Deployed memory d) {
        if (block.chainid != INK_SEPOLIA) revert WrongChain(block.chainid);
        address me = msg.sender;
        address feed = vm.envOr("FEED", REDSTONE_ETH_USD);
        uint256 staleness = vm.envOr("STALENESS", uint256(7 days));
        address signer = vm.envOr("SIGNER", 0x779B4689E78105270aaca2196C4c3fc24760886a);
        address keeper = vm.envOr("KEEPER", 0x5839cA0B384a96D02BA22698F612282ABbBeACa3);
        address payable platform = payable(vm.envOr("PLATFORM", 0x814b26C0Ec14626e38Aff89fc3b106D56CF26CEF));
        address payable community = payable(vm.envOr("COMMUNITY", 0xFf6b2fc9D60D4D065Da0e267fa2eB91D522738B9));
        uint256 maxBuyback = vm.envOr("MAX_BUYBACK", uint256(0.03 ether));

        vm.startBroadcast();
        d.skins = _skins(me, feed, staleness);
        d.vip = new ElyfishVip(me, feed, staleness, 5e8);   // $5 for 30 days
        d.vip.setDiscount(uint64(block.timestamp + 180 days - 1 hours), 2000, 3000, 4000);
        d.eggs = new ElyfishPetEggs(me, feed, staleness, 2e8);   // $2 for 10 eggs
        d.post = new ElyfishTradingPost(me, signer);

        d.revenue = new ElyfishRevenue(me, platform, community);
        d.token = new MockLaunchToken("Mock Elyfish", "mFISH", 1_000_000_000e18, me);
        d.router = new MockLaunchRouter(me, d.token, 10_000_000e18, 10_000);
        d.token.transfer(address(d.router), 500_000_000e18);
        d.revenue.setBuyback(address(d.router), address(d.token), PoolKey(address(0), address(d.token), 0x800000, 200, address(0)), true, true, maxBuyback);
        d.revenue.setKeeper(keeper, true);

        bytes4 withdraw = bytes4(keccak256("withdraw(address)"));
        d.skins.transferOwnership(address(d.revenue));
        _take(d.revenue, address(d.skins), withdraw, 0);
        d.vip.transferOwnership(address(d.revenue));
        _take(d.revenue, address(d.vip), withdraw, 0);
        d.eggs.transferOwnership(address(d.revenue));
        _take(d.revenue, address(d.eggs), withdraw, 0);
        d.post.transferOwnership(address(d.revenue));
        _take(d.revenue, address(d.post), bytes4(keccak256("withdrawFees(address)")), 1);
        vm.stopBroadcast();

        console.log("ElyfishSkins      ", address(d.skins));
        console.log("ElyfishVip        ", address(d.vip));
        console.log("ElyfishPetEggs    ", address(d.eggs));
        console.log("ElyfishTradingPost", address(d.post));
        console.log("ElyfishRevenue    ", address(d.revenue));
        console.log("MockLaunchToken   ", address(d.token));
        console.log("MockLaunchRouter  ", address(d.router));
    }

    /// the revenue split accepts a paid contract offered to it, and lists it with its split
    function _take(ElyfishRevenue rev, address target, bytes4 pull, uint8 split) private {
        rev.acceptOwnershipOf(target);
        rev.setSource(target, pull, split, true);
    }

    /// the 42 skins of skins.json: $2 common · $5 uncommon · $10 rare · $20 epic · $50 legendary, two on sale a week from now on
    function _skins(address me, address feed, uint256 staleness) private returns (ElyfishSkins) {
        string memory json = vm.readFile("./skins.json");
        uint256[] memory k = vm.parseJsonUintArray(json, ".kinds");
        uint256[] memory r = vm.parseJsonUintArray(json, ".rarities");
        uint256[] memory s = vm.parseJsonUintArray(json, ".supplies");
        uint8[] memory kinds = new uint8[](k.length);
        uint8[] memory rarities = new uint8[](k.length);
        uint16[] memory supplies = new uint16[](k.length);
        for (uint256 i = 0; i < k.length; i++) {
            kinds[i] = uint8(k[i]);
            rarities[i] = uint8(r[i]);
            supplies[i] = uint16(s[i]);
        }
        return new ElyfishSkins(
            me, feed, staleness, "https://cdn.elyfish.xyz/nft/v1/", "https://cdn.elyfish.xyz/nft/v1/collection.json", me, 500, kinds, rarities, supplies,
            ElyfishSkins.Sale({usd: [uint256(2e8), 5e8, 10e8, 20e8, 50e8], launch: 0, period: 604_800, perRound: 2})
        );
    }
}
