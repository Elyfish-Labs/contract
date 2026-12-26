// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Script, console} from "forge-std/Script.sol";
import {ElyfishSkins} from "../src/ElyfishSkins.sol";
import {ElyfishVip} from "../src/ElyfishVip.sol";
import {ElyfishPetEggs} from "../src/ElyfishPetEggs.sol";
import {ElyfishTradingPost} from "../src/ElyfishTradingPost.sol";
import {ElyfishRevenue} from "../src/ElyfishRevenue.sol";
import {AggregatorV3Interface} from "../src/interfaces/AggregatorV3Interface.sol";

/// Elyfish on Ink mainnet (chain 57073), before the game token exists: the four paid contracts and the revenue split
/// that owns them. There is no token and no router yet, so no buyback is set: the 40 % waits in the split
/// (`buybackPending`, nobody can take it out) until the owner points it at the launched token with `setBuyback`.
///
/// Refuses any other chain, and a price feed that is not a fresh ETH / USD one. The key is never in a file or the
/// environment: forge reads an encrypted keystore (--keystore) and asks for its password.
///
///   forge script script/DeployMainnet.s.sol --rpc-url ink --sender 0x<deployer> --keystore <file>                (a try)
///   … --broadcast --slow --verify --verifier blockscout --verifier-url https://explorer.inkonchain.com/api/      (real)
///
///   SIGNER, KEEPER, PLATFORM, COMMUNITY   the game server's listing signer, the keeper, the two wallets
///   FEED, STALENESS   the ETH / USD feed (RedStone) and the oldest answer accepted (25 hours: it is renewed daily)
contract DeployMainnet is Script {
    uint256 internal constant INK = 57_073;
    address internal constant REDSTONE_ETH_USD = 0xe5867B1d421f0b52697F16e2ac437e87d66D5fbF;

    struct Deployed {
        ElyfishSkins skins;
        ElyfishVip vip;
        ElyfishPetEggs eggs;
        ElyfishTradingPost post;
        ElyfishRevenue revenue;
    }

    error WrongChain(uint256 id);
    error BadFeed(int256 answer, uint256 updatedAt);

    function run() external returns (Deployed memory d) {
        if (block.chainid != INK) revert WrongChain(block.chainid);
        address me = msg.sender;
        address feed = vm.envOr("FEED", REDSTONE_ETH_USD);
        uint256 staleness = vm.envOr("STALENESS", uint256(25 hours));
        address signer = vm.envOr("SIGNER", 0x779B4689E78105270aaca2196C4c3fc24760886a);
        address keeper = vm.envOr("KEEPER", 0x5490B6AA2a0D2461DEECA78D55EF7729FC7Eb4aC);
        address payable platform = payable(vm.envOr("PLATFORM", 0x3bF7026B085a7Cd46AF84B83d18f6beE50d9E9A6));
        address payable community = payable(vm.envOr("COMMUNITY", 0x756Ff55786a7D062BCA82df950aE7D0422E685ab));
        _checkFeed(feed, staleness);

        vm.startBroadcast();
        d.skins = _skins(me, platform, feed, staleness);
        d.vip = new ElyfishVip(me, feed, staleness, 5e8);   // $5 for 30 days
        d.vip.setDiscount(uint64(block.timestamp + 180 days - 1 hours), 2000, 3000, 4000);
        d.eggs = new ElyfishPetEggs(me, feed, staleness, 2e8);   // $2 for 10 eggs
        d.post = new ElyfishTradingPost(me, signer);
        d.revenue = new ElyfishRevenue(me, platform, community);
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
    }

    /// a price between $100 and $100,000 an ETH, not older than what the contracts accept
    function _checkFeed(address feed, uint256 staleness) private view {
        (, int256 answer,, uint256 updatedAt,) = AggregatorV3Interface(feed).latestRoundData();
        int256 unit = int256(10 ** uint256(AggregatorV3Interface(feed).decimals()));
        if (answer < 100 * unit || answer > 100_000 * unit || updatedAt + staleness < block.timestamp) revert BadFeed(answer, updatedAt);
    }

    /// the revenue split accepts a paid contract offered to it, and lists it with its split
    function _take(ElyfishRevenue rev, address target, bytes4 pull, uint8 split) private {
        rev.acceptOwnershipOf(target);
        rev.setSource(target, pull, split, true);
    }

    /// the 42 skins of skins.json: $2 common · $5 uncommon · $10 rare · $20 epic · $50 legendary, two on sale a week from now
    /// on; 5 % royalty on resales to the team wallet
    function _skins(address me, address royalties, address feed, uint256 staleness) private returns (ElyfishSkins) {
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
            me, feed, staleness, "https://cdn.elyfish.xyz/nft/v1/", "https://cdn.elyfish.xyz/nft/v1/collection.json", royalties, 500, kinds, rarities, supplies,
            ElyfishSkins.Sale({usd: [uint256(2e8), 5e8, 10e8, 20e8, 50e8], launch: 0, period: 604_800, perRound: 2})
        );
    }
}
