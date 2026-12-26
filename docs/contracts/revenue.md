# ElyfishRevenue

Owns the four paid contracts, divides their ETH, and buys back and burns the game token.
[Source](../../src/ElyfishRevenue.sol)

## For anyone

| Function | What it does |
|---|---|
| `sweep()` | Pulls the ETH out of every listed contract and books it. A contract that is empty or fails is skipped |
| `sweepOne(target)` | The same for one contract |
| `release()` | Pays the platform and community wallets what is booked for them |
| `burnHeld()` | Burns any of the game token this contract holds |

ETH sent here directly is divided with split 0, like a sale.

## For the owner or a keeper

`buyback(amountIn, minOut, deadline)` spends up to `maxBuyback` of the buyback share on the game token through the
launchpad's router and burns what arrives, in one transaction. `minOut` can't be zero. It has to come from a quote made
off chain, because a minimum computed in the same block gives no protection against a sandwich. The contract measures its
own token balance before and after and ignores the amount the router reports.

If the token has `burn()`, that is used. Otherwise the tokens go to `0x…dEaD`.

## For the owner

| Function | What it does |
|---|---|
| `exec(target, data)` | Calls a paid contract's settings: price, grant, airdrop, pause. Refuses `withdraw`, `withdrawFees`, `transferOwnership` and `renounceOwnership` |
| `setWallets(platform, community)` | Changes the two wallets |
| `setSplit(id, platform, community, buyback)` | Changes a split or adds one |
| `setSource(target, pull, split, listed)` | Lists or delists a paid contract |
| `setBuyback(router, token, key, zeroForOne, burnByCall, maxBuyback)` | Points the buyback at a token's pool |
| `setKeeper(keeper, on)` | Allows or removes a keeper |
| `acceptOwnershipOf(target)`, `handOver(target, newOwner)` | Take over a paid contract, or give one away after sweeping it |

## Read

| Function | Returns |
|---|---|
| `platformOwed()`, `communityOwed()`, `buybackPending()` | ETH booked and not yet sent |
| `booked()` | The three together, always equal to the balance |
| `buybackSpent()`, `burned()` | Totals since deployment |
| `split(id)`, `splitCount()`, `sourceList()`, `sources(target)`, `poolKey()` | The current settings |

Limits: 16 sources (`MAX_SOURCES`), 8 splits (`MAX_SPLITS`).

## Events and errors

Events: `Received` (who paid, which split, and the three amounts), `Swept`, `Released`, `BoughtBack`, `Burned`,
`Executed`, `SplitSet`, `SourceSet`, `WalletsSet`, `BuybackSet`, `KeeperSet`.

| Error | Meaning |
|---|---|
| `Refused(selector)` | `exec` was asked for a function it never calls |
| `CallFailed(reason)` | The paid contract reverted; `reason` holds its error |
| `NotKeeper(who)` | Only the owner or a keeper may run a buyback |
| `NoMinimum()`, `TooMuch(amount, limit)`, `NoBuyback()` | The buyback was refused |
| `NotListed(target)`, `BadSplit()`, `TooMany()`, `ZeroAddress()` | A setting was refused |
