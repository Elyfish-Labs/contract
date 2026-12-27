# Elyfish contract docs

Five contracts run the paid side of [Elyfish](https://elyfish.xyz), a free 3D fishing game, on
[Ink](https://inkonchain.com). Four of them sell something. The fifth owns the other four and divides what they earn.

| Page | Read it when you want to |
|---|---|
| [Architecture](architecture.md) | see how the contracts, the game server and the keeper work together |
| [Elyfish on Ink](ink.md) | find networks, RPC addresses, the price feed, and the steps to deploy and verify |
| [Integration guide](integration.md) | read VIP status, buy eggs or a skin, or check a listing from your own code |
| [Security](security.md) | know who can do what, which limits are fixed, and what the tests prove |

## Contract reference

| Contract | In one line |
|---|---|
| [ElyfishVip](contracts/vip.md) | Sells 30-day VIP periods and stores when each wallet's VIP ends |
| [ElyfishPetEggs](contracts/pet-eggs.md) | Sells packs of 10 eggs and counts each wallet's packs |
| [ElyfishSkins](contracts/skins.md) | 10,000 ERC-721 rod and bobber skins, two on sale each week |
| [ElyfishTradingPost](contracts/trading-post.md) | Settles sales of game items between players, from signed listings |
| [ElyfishRevenue](contracts/revenue.md) | Owns the four above, splits their ETH, buys back $ELYFISH and burns it |
| [ElyfishSwapRouter](../src/ElyfishSwapRouter.sol) | Passes the buyback's ETH to the token's Uniswap v4 pool; keeps nothing |

To play the game, go to [elyfish.xyz](https://elyfish.xyz). It is free and runs in the browser.
