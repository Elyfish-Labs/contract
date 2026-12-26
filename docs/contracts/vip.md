# ElyfishVip

Stores one number per wallet: when its VIP ends. The game gives perks while that time is in the future.
[Source](../../src/ElyfishVip.sol)

A period is 30 days and costs $5. New time is added to what is left, up to 365 days ahead. An owner-set discount can
make 90, 180 and 360 days cheaper for a while. It ends by itself.

## Buy

| Function | What it does |
|---|---|
| `buy(periods)` payable | Buys 1 to 12 periods for the caller |
| `buyFor(wallet, periods)` payable | Buys them for any wallet, as a gift. Change goes back to the payer |
| `claimAirdrop(proof)` | Claims the open airdrop round, once per wallet, with a Merkle proof |

## Read

| Function | Returns |
|---|---|
| `vipUntil(wallet)` | Unix time when VIP ends, 0 if it never started |
| `isVip(wallet)`, `timeLeft(wallet)` | Whether VIP is on, and the seconds left |
| `quote(periods)` | The cost now in wei, rounded up, discount included |
| `usdCost(periods)`, `discountBps(periods)` | The cost in USD (8 decimals), and the discount in basis points |
| `ethUsd()` | The checked feed rate and its decimals |
| `isEligible(wallet, proof)` | Whether the proof is valid for this round |

## Owner

`grant(wallets, days)`, `setAirdrop(root, days)`, `setPrice(usd)`, `setDiscount(until, bps90, bps180, bps360)`,
`setPriceFeed(feed, maxStaleness)`, `pause()`, `unpause()`, `withdraw(to)`.

`ElyfishRevenue` is the owner, so these go through its `exec`, which refuses `withdraw`.

## Fixed limits

| Constant | Value |
|---|---|
| `PERIOD` | 30 days |
| `MAX_PERIODS` | 12 per purchase |
| `MAX_AHEAD` | 365 days |
| `MAX_USD_PRICE` | $1,000 a period |
| `MAX_DISCOUNT_BPS` | 9,000 (90 %) |
| `MAX_DISCOUNT_WINDOW` | 180 days from when it is set |
| `MAX_STALENESS_CAP` | 7 days |
| `MAX_BATCH` | 500 wallets per grant |

A purchase that would pass 365 days is refused with `TooFarAhead`. A gift that would is cut off at 365 days.

## Events and errors

Events: `VipBought`, `VipGranted`, `AirdropOpened`, `AirdropClaimed`, `PriceSet`, `DiscountSet`, `PriceFeedSet`,
`Withdrawn`.

| Error | Meaning |
|---|---|
| `Underpaid(cost, sent)` | Not enough ETH. Ask `quote` again and add a small margin |
| `BadPeriods(periods)` | 0 or more than 12 |
| `TooFarAhead(until)` | VIP would run more than 365 days ahead |
| `BadPrice()`, `StalePrice(updatedAt)` | The feed's answer can't be used |
| `NoAirdrop()`, `AlreadyClaimed(round, wallet)`, `NotEligible(wallet)` | The claim was refused |

The airdrop tree is an OpenZeppelin `StandardMerkleTree` with leaves of type `["address"]`.
