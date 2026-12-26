# ElyfishPetEggs

Sells packs of 10 pet eggs for $2 a pack and keeps one counter per wallet. [Source](../../src/ElyfishPetEggs.sol)

The contract knows nothing about pets. `packsOf(wallet)` only goes up. The game server compares it with the packs it has
already credited, adds the difference as eggs, and hatches them with the odds published in the
[game docs](https://elyfish.xyz/docs/game/pets).

## Buy

| Function | What it does |
|---|---|
| `buy(packs)` payable | Buys 1 to 10 packs for the caller |
| `buyFor(wallet, packs)` payable | Buys them for any wallet. Change goes back to the payer |

## Read

| Function | Returns |
|---|---|
| `packsOf(wallet)` | Every pack the wallet ever got, bought or granted |
| `eggsOf(wallet)` | The same, times 10. It does not say how many are still unhatched |
| `quote(packs)` | The cost now in wei, rounded up |
| `ethUsd()` | The checked feed rate and its decimals |

## Owner

`grant(wallets, packs)`, `setPrice(usd)`, `setPriceFeed(feed, maxStaleness)`, `pause()`, `unpause()`, `withdraw(to)`.
As with VIP, the owner is `ElyfishRevenue`.

## Fixed limits

| Constant | Value |
|---|---|
| `EGGS_PER_PACK` | 10 |
| `MAX_PACKS` | 10 per purchase or grant |
| `MAX_USD_PRICE` | $1,000 a pack |
| `MAX_STALENESS_CAP` | 7 days |
| `MAX_BATCH` | 500 wallets per grant |

## Events and errors

Events: `PacksBought`, `PacksGranted`, `PriceSet`, `PriceFeedSet`, `Withdrawn`.

Errors: `Underpaid(cost, sent)`, `BadPacks(packs)`, `BadPrice()`, `StalePrice(updatedAt)`, `BadFeed()`,
`PriceTooHigh(usd)`, `BadBatch(size)`, `ZeroAddress()`, `TransferFailed()`.
