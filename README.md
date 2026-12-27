# Elyfish Contracts

![Players fishing off the north beach in Elyfish](docs/images/elyfish.webp)

![Solidity](https://img.shields.io/badge/solidity-0.8.28-363636?logo=solidity)
![Foundry](https://img.shields.io/badge/built%20with-Foundry-1f2937)
![Tests](https://img.shields.io/badge/tests-199%20passing-38bdf8)
![Coverage](https://img.shields.io/badge/line%20coverage-99.8%25-38bdf8)
![Network](https://img.shields.io/badge/network-Ink%20mainnet-0a1220)

The on-chain side of **[Elyfish](https://elyfish.xyz)**, a free 3D fishing game that runs in the browser. Players
pay in ETH for VIP time, pet eggs and NFT rods and bobbers, and they trade game items with each other. Every payment
is split on chain: 30 % goes to the platform (team), 30 % to the community pool, and 40 % is kept to buy back
**$ELYFISH**, the game token, and burn it.

- [Documentation](#documentation)
- [Contracts](#contracts)
- [How the money flows](#how-the-money-flows)
- [Deployments](#deployments)
- [Test results](#test-results)
- [Getting started](#getting-started)
- [Security model](#security-model)
- [Help and community](#help-and-community)
- [Maintainers](#maintainers)

## Documentation

| | |
|---|---|
| [Architecture](docs/architecture.md) | How the contracts, the game server and the keeper fit together |
| [Elyfish on Ink](docs/ink.md) | Networks, price feed, and how to deploy and verify |
| [Contract reference](docs/README.md#contract-reference) | Every function, limit, event and error, one page per contract |
| [Integration guide](docs/integration.md) | Working examples with viem and `cast` |
| [Security](docs/security.md) | Who can do what, known trade-offs, how to report a problem |

New here? Start with [why the game uses Ink](docs/ink.md#why-ink).

## Contracts

| Contract | What it does |
|---|---|
| [`ElyfishVip`](src/ElyfishVip.sol) | VIP at $5 per 30 days, paid in ETH at the ETH / USD feed rate. Buy for yourself or as a gift. Longer purchases can be cheaper for a while: a discount on 90, 180 and 360 days that ends by itself, at most 180 days after it was set. The owner can grant VIP and run Merkle airdrop rounds. |
| [`ElyfishPetEggs`](src/ElyfishPetEggs.sol) | Pet egg packs: 10 eggs for $2. The contract counts each wallet's packs; the game server hatches them once. |
| [`ElyfishSkins`](src/ElyfishSkins.sol) | ERC-721 rods and bobbers: 10,000 tokens, priced in USD per rarity, with ERC-2981 royalties and ERC-4906 metadata refresh. A rotation fixed at deployment: two skins are on sale each week (one legendary and one epic in the first), in a shuffled order that starts again after every skin has had its week. |
| [`ElyfishTradingPost`](src/ElyfishTradingPost.sol) | A player-to-player market. The game server signs each listing (EIP-712). The buyer pays the seller 97 % and the trading post keeps a 3 % fee. |
| [`ElyfishRevenue`](src/ElyfishRevenue.sol) | Owns the four contracts above and splits their revenue. It pays the platform and community wallets, then buys back $ELYFISH (the game token) through the router below and burns it. |
| [`ElyfishSwapRouter`](src/ElyfishSwapRouter.sol) | The buyback's way into Uniswap v4: exact ETH in, token out, and a quote. No owner, no storage, no fee; it keeps nothing. |
| [`ILaunchRouter`](src/interfaces/ILaunchRouter.sol) | The two router functions the buyback uses (Uniswap v4 pool key, exact-input swap and quote). |
| [`testnet/`](src/testnet) | Stand-ins: an ETH / USD price feed (tests only; Ink Sepolia has RedStone), a launch token and a router with the same ABI as a launchpad's. |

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
  R -->|buyback| RT[ElyfishSwapRouter] -->|ELYFISH| B[(burned)]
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

Ink mainnet (chain id `57073`, RPC `https://rpc-gel.inkonchain.com`, explorer `https://explorer.inkonchain.com`):

| Contract | Address |
|---|---|
| ElyfishRevenue | `0x3c10e06F9ab192b148465a0923Ae0b6689B577Bb` |
| ElyfishVip | `0xFf4493275B34ACD4c843Ae49aa9807116F421ff3` |
| ElyfishPetEggs | `0x35254168d2Ca0d7734273175C5AAc455cac47725` |
| ElyfishSkins | `0xeEfB3B129EB0d4a0842b44e21A42BCCd00A9761B` |
| ElyfishTradingPost | `0x7c34BA560f6194d7C44FCe3733D29528e53bCF90` |
| Chainlink ETH / USD feed | `0x963d5d3aD2Dfd3fe759d376fF62A0963176DBdF5` |
| Game token, ELYFISH (ticker FISH) | `0x5db9BaE9b95978DdE55e65f6c16C50bdb070bc18` |
| ElyfishSwapRouter (the buyback's way into Uniswap v4) | `0x4682872AD0591592995823A9aFf716c77b8a3606` |

| Wallet | Address | Role |
|---|---|---|
| Deployer | `0x3043A9459059386c7109d73b9DC3C6eCfEb3E09B` | owns ElyfishRevenue |
| Team | `0x3bF7026B085a7Cd46AF84B83d18f6beE50d9E9A6` | receives the 30 % platform share |
| Community | `0x756Ff55786a7D062BCA82df950aE7D0422E685ab` | receives the 30 % community share |
| Keeper | `0x5490B6AA2a0D2461DEECA78D55EF7729FC7Eb4aC` | runs sweep, release and buyback |
| Developer | `0x9C06C48D3438be654A41EFD24087AA19Bc124bb9` | no role in the contracts |

ElyfishRevenue owns VIP, pet eggs, skins and the trading post. The buyback was connected to
the token on 27 December 2026 with [`SetBuyback`](script/SetBuyback.s.sol): the ETH / FISH pool on Uniswap v4 (fee `0`,
tick spacing `60`, hook `0xCc3481b6Dbae518fb710447F8b0c6E67302F3ffF`), at most 0.02 ETH per buyback.

## Test results

`forge test` with 2,000 runs per fuzz test, and 256 runs × 64 calls per invariant (16,384 random calls each, with
`fail_on_revert = false`).

| Suite | Unit | Fuzz | Invariant | Result |
|---|---|---|---|---|
| ElyfishVip | 37 | 6 | — | ✅ 43 / 43 |
| ElyfishPetEggs | 16 | 2 | — | ✅ 18 / 18 |
| ElyfishSkins | 29 | 8 | — | ✅ 37 / 37 |
| SkinsSchedule (the weekly rotation) | 11 | 3 | — | ✅ 14 / 14 |
| ElyfishTradingPost | 24 | 6 | — | ✅ 30 / 30 |
| ElyfishRevenue | 27 | 3 | — | ✅ 30 / 30 |
| VipInvariant | — | — | 5 | ✅ 5 / 5 |
| Invariant (skins) | — | — | 5 | ✅ 5 / 5 |
| ScheduleInvariant (skins) | — | — | 4 | ✅ 4 / 4 |
| TradingPostInvariant | — | — | 5 | ✅ 5 / 5 |
| RevenueInvariant | — | — | 5 | ✅ 5 / 5 |
| MockPriceFeed | 2 | — | — | ✅ 2 / 2 |
| LiveCheck (the deployed collection, on a fork) | 1 | — | — | ✅ 1 / 1 |
| SwapRouterFork (the real pool and revenue contract, on an Ink fork) | 4 | 1 | — | ✅ 5 / 5 |
| **Total** | **151** | **29** | **24** | **✅ 204 / 204** |

Every one of the 24 invariants held through all its runs, with 0 reverts. Among them:

- **Revenue:** the balance always equals what is booked; each side gets exactly its share; everything bought back is burned and the supply falls by that much; buyback ETH reaches only the router; the split keeps owning the paid contracts.
- **Trading post:** the balance equals fees plus what sellers are owed; listings move only open → sold or cancelled; the money adds up; every sale is on record once, with its seller and price, in its buyer's list; no exploit gets through.
- **VIP:** the balance is what was paid minus what was withdrawn; nobody gets VIP more than a year ahead; an airdrop is claimed once, and only by wallets on the list.
- **Skins:** funds and supply add up; token blocks fill from the start; tokens stay what they were minted as; only the owner can do owner things.
- **Skins' rotation** (`test/SkinsSchedule.t.sol`): nothing is ever minted while its skin is not on sale, by a buyer or by the owner; a skin on sale with stock is never refused to a paying buyer; a round's skins never change inside the round and every cycle brings the same skins back in the same rounds; at any time exactly two skins are on sale, the two the clock says. Fuzzed over any launch, round length, number of skins a round, deployment block and any collection.

`forge coverage` (contracts in `src/`; ElyfishSwapRouter is tested on a fork and is not in this table):

| File | Lines | Statements | Branches | Functions |
|---|---|---|---|---|
| ElyfishRevenue.sol | 100.00 % (153/153) | 99.50 % (201/202) | 100.00 % (45/45) | 100.00 % (27/27) |
| ElyfishTradingPost.sol | 100.00 % (80/80) | 100.00 % (117/117) | 100.00 % (18/18) | 100.00 % (15/15) |
| ElyfishVip.sol | 100.00 % (106/106) | 100.00 % (155/155) | 100.00 % (30/30) | 100.00 % (25/25) |
| ElyfishSkins.sol | 100.00 % (174/174) | 99.63 % (271/272) | 97.22 % (35/36) | 100.00 % (34/34) |
| ElyfishPetEggs.sol | 98.36 % (60/61) | 100.00 % (88/88) | 100.00 % (15/15) | 93.33 % (14/15) |
| testnet/MockLaunchRouter.sol | 100.00 % (27/27) | 100.00 % (34/34) | 100.00 % (7/7) | 100.00 % (7/7) |
| testnet/MockLaunchToken.sol | 100.00 % (4/4) | 100.00 % (2/2) | — | 100.00 % (2/2) |
| testnet/MockPriceFeed.sol | 100.00 % (30/30) | 100.00 % (27/27) | 100.00 % (3/3) | 100.00 % (10/10) |
| **Total** | **99.84 %** (634/635) | **99.78 %** (895/897) | **99.35 %** (153/154) | **99.26 %** (134/135) |

## Getting started

You need [Foundry](https://book.getfoundry.sh/getting-started/installation).

```bash
# libraries in lib/ (once, if the folder is empty): forge-std 1.17.0 and OpenZeppelin Contracts 5.4.0
forge install foundry-rs/forge-std@v1.17.0 OpenZeppelin/openzeppelin-contracts@v5.4.0 --no-git
forge build
forge test                                 # unit, fuzz and invariant tests
forge test --match-contract RevenueInvariantTest -vv
# the swap router against the real pool; skipped without the fork
forge test --match-contract SwapRouterFork --fork-url https://rpc-gel.inkonchain.com --evm-version cancun
forge coverage --report summary --no-match-coverage "(test|script|lib)/"
```

### Deploy

`DeployAll` never reads a key: forge asks for it. The single scripts read `PRIVATE_KEY` and their settings from the
environment. Run them against the `ink_sepolia` endpoint in
[`foundry.toml`](foundry.toml). Run once without `--broadcast` to simulate first.

```bash
# everything at once: the four paid contracts, the stand-in token and router, and the revenue split that owns them.
# forge asks for the deployer's key (or: --account <keystore name>); leave out --broadcast to try it first
forge script script/DeployAll.s.sol --rpc-url ink_sepolia --sender 0x… --interactives 1 --broadcast \
  --verify --verifier blockscout --verifier-url https://explorer-sepolia.inkonchain.com/api/
```

The other scripts deploy one contract each; they are the way to mainnet.

For mainnet, leave out `MOCK`. Instead, pass `TOKEN` (the game token), `ROUTER` (the launchpad's router), `HOOK`
and `TICK_SPACING=200`.

Keep private keys out of files and shell history. Pass them only through the environment of the command that needs them.

## Security model

- **Funds leave only through the split.** ElyfishRevenue is the owner of every paid contract, and `exec` refuses their withdraw and ownership functions.
- **Two-step ownership** everywhere (`Ownable2Step`). Handing a contract back (`handOver`) sweeps its ETH into the split first.
- **Prices come from the ETH / USD feed.** The contracts reject a stale or non-positive answer, and they cap the USD prices.
- **Buybacks are bounded.** They need a non-zero `minOut`, are capped by `maxBuyback`, and check the balance change instead of trusting the router's return value.
- **Trading post listings are EIP-712 signatures** from the game server, with a price range and an expiry. A seller whose wallet refuses payment can withdraw it later.
- **Payouts never block.** A wallet that refuses ETH keeps its share booked until a later `release`.

The contracts have not had an outside audit. They hold real ETH on Ink mainnet.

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
