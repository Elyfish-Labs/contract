# Elyfish Contracts

![Solidity](https://img.shields.io/badge/solidity-0.8.28-363636?logo=solidity)
![Foundry](https://img.shields.io/badge/built%20with-Foundry-1f2937)
![Tests](https://img.shields.io/badge/tests-193%20passing-38bdf8)
![Coverage](https://img.shields.io/badge/line%20coverage-99.8%25-38bdf8)
![Network](https://img.shields.io/badge/network-Robinhood%20Chain%20testnet-0a1220)

The on-chain side of **[Elyfish](https://elyfish.xyz)**, a free 3D fishing game that runs in the browser. Players
pay in ETH for VIP time, pet eggs and NFT rods and bobbers, and they trade game items with each other. Every payment
is split on chain: 30 % goes to the platform (team), 30 % to the community pool, and 40 % buys back **$ELYFISH**, the
game token, and burns it.

- [Contracts](#contracts)
- [How the money flows](#how-the-money-flows)
- [Deployments](#deployments)
- [Test results](#test-results)
- [Getting started](#getting-started)
- [Security model](#security-model)
- [Help and community](#help-and-community)
- [Maintainers](#maintainers)

## Contracts

| Contract | What it does |
|---|---|
| [`ElyfishVip`](src/ElyfishVip.sol) | VIP at $5 per 30 days, paid in ETH at the ETH / USD feed rate. Buy for yourself or as a gift. Longer purchases can be cheaper for a while: a discount on 90, 180 and 360 days that ends by itself, at most 180 days after it was set. The owner can grant VIP and run Merkle airdrop rounds. |
| [`ElyfishPetEggs`](src/ElyfishPetEggs.sol) | Pet egg packs: 10 eggs for $2. The contract counts each wallet's packs; the game server hatches them once. |
| [`ElyfishSkins`](src/ElyfishSkins.sol) | ERC-721 rods and bobbers: 10,000 tokens, priced in USD per rarity, with ERC-2981 royalties and ERC-4906 metadata refresh. A rotation fixed at deployment: two skins are on sale each week (one legendary and one epic in the first), in a shuffled order that starts again after every skin has had its week. |
| [`ElyfishTradingPost`](src/ElyfishTradingPost.sol) | A player-to-player market. The game server signs each listing (EIP-712). The buyer pays the seller 97 % and the trading post keeps a 3 % fee. |
| [`ElyfishRevenue`](src/ElyfishRevenue.sol) | Owns the four contracts above and splits their revenue. It pays the platform and community wallets, then buys back $ELYFISH (the game token) through the launchpad router and burns it. |
| [`ILaunchRouter`](src/interfaces/ILaunchRouter.sol) | The part of the [Montra](https://montramarkets.xyz) LaunchRouter the buyback uses (Uniswap v4 pool key, exact-input swap). |
| [`testnet/`](src/testnet) | Testnet stand-ins: an ETH / USD price feed, a launch token and a router with the same ABI as Montra's. |

All contracts use OpenZeppelin `Ownable2Step`, `Pausable` and `ReentrancyGuard` where they hold or move funds.

## How the money flows

```mermaid
flowchart LR
  P[Players] -->|ETH| VIP[ElyfishVip]
  P -->|ETH| EGG[ElyfishPetEggs]
  P -->|ETH| NFT[ElyfishSkins]
  P -->|ETH| TP[ElyfishTradingPost]
  TP -->|97 %| S[Seller]
  VIP & EGG & NFT -->|sweep| R[ElyfishRevenue]
  TP -->|3 % fee| R
  R -->|release| PL[Platform wallet]
  R -->|release| CO[Community wallet]
  R -->|buyback| RT[Launchpad router] -->|ELYFISH| B[(burned)]
```

| Source | Platform (team) | Community | Buy back $ELYFISH and burn |
|---|---|---|---|
| VIP, pet eggs, NFT rods and bobbers | 30 % | 30 % | 40 % |
| Trading post fee (3 % of each sale) | 1 % | — | 2 % |

Advertising (ad banners in the game and Beach Party Launch) is booked with the team off chain. The team sends 50 % of
every booking into `ElyfishRevenue`, where it is split like a sale (ETH from anyone who is not a listed source uses
split 0), and keeps the other 50 %.

- **`sweep()` / `sweepOne(target)`:** anyone may call these. They pull the ETH from the paid contracts, and the contract books it to each side the moment it arrives.
- **`release()`:** anyone may call this. It pays the platform and community wallets what is owed to them.
- **`buyback(amountIn, minOut, deadline)`:** only the owner or a keeper may call this. It needs a minimum output and is capped by `maxBuyback`. It burns exactly what arrived, in the same transaction.
- **`exec(target, data)`:** owner only. It calls a paid contract's own settings (price, grant, airdrop, pause). It refuses their withdraw functions and ownership changes, so ETH can only leave through the split.

A keeper, a small off-chain service, that calls `sweep`, `release` and `buyback` every 30 minutes.

## Deployments

Robinhood Chain testnet (chain id `46630`, RPC `https://robinhood-sepolia-rpc.publicnode.com`, explorer `https://explorer.testnet.chain.robinhood.com`):

| Contract | Address |
|---|---|
| ElyfishRevenue | `0xDAdA65B98227723678D61988A62569469B70C77c` |
| ElyfishVip | `0xb3e567dFd03128f9ab1B36b889E47bCaf7463da5` |
| ElyfishPetEggs | `0x52281FA594127bc7ebCD8D10bbE3beab3D9eEf02` |
| ElyfishSkins | `0x8404b3D909a4Cff37D4BD2fb127B6f7B5F18C046` |
| ElyfishTradingPost | `0xD77D4D6eFe78aaeDF5657d07032BCa9379ddC756` |
| MockPriceFeed (ETH / USD) | `0x9B76127f05e951687dED0853A9589429126b2E7E` |
| MockLaunchToken (mFISH) | `0x80a6Fa43C40480a2Ec8369592Ca3e92EdcF31fe3` |
| MockLaunchRouter | `0x752c035065b94845E7dC78B21ca3551BFE247bfE` |

ElyfishRevenue owns VIP, pet eggs, skins and the trading post. On mainnet (Robinhood Chain, chain id `4663`), the mocks are
replaced by a real ETH / USD feed, the game token from the Montra launchpad and Montra's LaunchRouter.

## Test results

`forge test` with 2,000 runs per fuzz test, and 256 runs × 64 calls per invariant (16,384 random calls each, with
`fail_on_revert = false`).

| Suite | Unit | Fuzz | Invariant | Result |
|---|---|---|---|---|
| ElyfishVip | 37 | 6 | — | ✅ 43 / 43 |
| ElyfishPetEggs | 16 | 2 | — | ✅ 18 / 18 |
| ElyfishSkins | 28 | 7 | — | ✅ 35 / 35 |
| SkinsSchedule (the weekly rotation) | 11 | 3 | — | ✅ 14 / 14 |
| ElyfishTradingPost | 22 | 5 | — | ✅ 27 / 27 |
| ElyfishRevenue | 27 | 3 | — | ✅ 30 / 30 |
| VipInvariant | — | — | 5 | ✅ 5 / 5 |
| Invariant (skins) | — | — | 5 | ✅ 5 / 5 |
| ScheduleInvariant (skins) | — | — | 4 | ✅ 4 / 4 |
| TradingPostInvariant | — | — | 4 | ✅ 4 / 4 |
| RevenueInvariant | — | — | 5 | ✅ 5 / 5 |
| LiveCheck (the deployed collection, on a fork) | 1 | — | — | ✅ 1 / 1 |
| **Total** | **142** | **26** | **23** | **✅ 191 / 191** |

Every one of the 18 invariants held through all its runs, with 0 reverts. Among them:

- **Revenue:** the balance always equals what is booked; each side gets exactly its share; everything bought back is burned and the supply falls by that much; buyback ETH reaches only the router; the split keeps owning the paid contracts.
- **Trading post:** the balance equals fees plus what sellers are owed; listings move only open → sold or cancelled; the money adds up; no exploit gets through.
- **VIP:** the balance is what was paid minus what was withdrawn; nobody gets VIP more than a year ahead; an airdrop is claimed once, and only by wallets on the list.
- **Skins:** funds and supply add up; token blocks fill from the start; tokens stay what they were minted as; only the owner can do owner things.
- **Skins' rotation** (`test/SkinsSchedule.t.sol`): nothing is ever minted while its skin is not on sale, by a buyer or by the owner; a skin on sale with stock is never refused to a paying buyer; a round's skins never change inside the round and every cycle brings the same skins back in the same rounds; at any time exactly two skins are on sale, the two the clock says. Fuzzed over any launch, round length, number of skins a round, deployment block and any collection.

`forge coverage` (contracts in `src/`):

| File | Lines | Statements | Branches | Functions |
|---|---|---|---|---|
| ElyfishRevenue.sol | 100.00 % (153/153) | 99.50 % (201/202) | 100.00 % (45/45) | 100.00 % (27/27) |
| ElyfishTradingPost.sol | 100.00 % (66/66) | 100.00 % (101/101) | 100.00 % (17/17) | 100.00 % (13/13) |
| ElyfishVip.sol | 100.00 % (106/106) | 100.00 % (155/155) | 100.00 % (30/30) | 100.00 % (25/25) |
| ElyfishSkins.sol | 100.00 % (164/164) | 99.60 % (251/252) | 97.14 % (34/35) | 100.00 % (33/33) |
| ElyfishPetEggs.sol | 98.36 % (60/61) | 100.00 % (88/88) | 100.00 % (15/15) | 93.33 % (14/15) |
| testnet/MockLaunchRouter.sol | 100.00 % (27/27) | 100.00 % (34/34) | 100.00 % (7/7) | 100.00 % (7/7) |
| testnet/MockLaunchToken.sol | 100.00 % (4/4) | 100.00 % (2/2) | — | 100.00 % (2/2) |
| testnet/MockPriceFeed.sol | 100.00 % (17/17) | 100.00 % (11/11) | 100.00 % (2/2) | 100.00 % (6/6) |
| **Total** | **99.82 %** (549/550) | **99.75 %** (796/798) | **99.30 %** (141/142) | **99.12 %** (112/113) |

## Getting started

You need [Foundry](https://book.getfoundry.sh/getting-started/installation).

```bash
# libraries in lib/ (once, if the folder is empty): forge-std 1.17.0 and OpenZeppelin Contracts 5.4.0
forge install foundry-rs/forge-std@v1.17.0 OpenZeppelin/openzeppelin-contracts@v5.4.0 --no-git
forge build
forge test                                 # unit, fuzz and invariant tests
forge test --match-contract RevenueInvariantTest -vv
forge coverage --report summary --no-match-coverage "(test|script|lib)/"
```

### Deploy

Each script reads `PRIVATE_KEY` and its settings from the environment. Run it against the `robinhood_testnet` endpoint in
[`foundry.toml`](foundry.toml). Run once without `--broadcast` to simulate first.

```bash
# NFT skins and a testnet ETH / USD feed (skins come from skins.json)
forge script script/Deploy.s.sol --rpc-url robinhood_testnet --broadcast

# VIP, pet eggs and the trading post (FEED from the step above; SIGNER = the game server's listing signer)
FEED=0x… STALENESS=604800 DISCOUNT_DAYS=180 forge script script/DeployVip.s.sol --rpc-url robinhood_testnet --broadcast
FEED=0x… STALENESS=604800 forge script script/DeployPetEggs.s.sol --rpc-url robinhood_testnet --broadcast
SIGNER=0x… forge script script/DeployTradingPost.s.sol --rpc-url robinhood_testnet --broadcast

# the revenue split; it takes over the four contracts in the same run
MOCK=true PLATFORM=0x… COMMUNITY=0x… VIP=0x… EGGS=0x… SKINS=0x… POST=0x… \
  forge script script/DeployRevenue.s.sol --rpc-url robinhood_testnet --broadcast
```

For mainnet, leave out `MOCK`. Instead, pass `TOKEN` (the Montra launch token), `ROUTER` (the LaunchRouter), `HOOK`
and `TICK_SPACING=200`.

Keep private keys out of files and shell history. Pass them only through the environment of the command that needs them.

## Security model

- **Funds leave only through the split.** ElyfishRevenue is the owner of every paid contract, and `exec` refuses their withdraw and ownership functions.
- **Two-step ownership** everywhere (`Ownable2Step`). Handing a contract back (`handOver`) sweeps its ETH into the split first.
- **Prices come from the ETH / USD feed.** The contracts reject a stale or non-positive answer, and they cap the USD prices.
- **Buybacks are bounded.** They need a non-zero `minOut`, are capped by `maxBuyback`, and check the balance change instead of trusting the router's return value.
- **Trading post listings are EIP-712 signatures** from the game server, with a price range and an expiry. A seller whose wallet refuses payment can withdraw it later.
- **Payouts never block.** A wallet that refuses ETH keeps its share booked until a later `release`.

The contracts have not had an external audit yet.

## Help and community

- Game: [elyfish.xyz](https://elyfish.xyz)
- Discord: [discord.gg/GENh6J4g93](https://discord.gg/GENh6J4g93)
- X: [@elyfishxyz](https://x.com/elyfishxyz)
- Source and issues: [github.com/Elyfish-Labs](https://github.com/Elyfish-Labs)
- Foundry documentation: [book.getfoundry.sh](https://book.getfoundry.sh/)

## Maintainers

Built and maintained by **Elyfish Labs**. Questions, bug reports and ideas are welcome on
[Discord](https://discord.gg/GENh6J4g93) or as issues on [GitHub](https://github.com/Elyfish-Labs). Please report
security problems privately on Discord, not in a public issue.
