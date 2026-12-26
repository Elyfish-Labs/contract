# Architecture

The game keeps almost everything on its own server: fish, coins, crops, levels, houses. The contracts handle payments
and ownership. The server reads them and never asks them to trust it, except in one place, the trading post, where it
signs listings.

```mermaid
flowchart TB
    P(["Player's wallet"])
    subgraph Ink
      VIP[ElyfishVip]
      EGG[ElyfishPetEggs]
      NFT[ElyfishSkins]
      TP[ElyfishTradingPost]
      REV{{ElyfishRevenue}}
      FEED[(Chainlink ETH / USD)]
      RT[Launchpad router]
    end
    SRV["Game server"]
    KEEP["Keeper, every 30 min"]
    SELL(["Seller's wallet"])

    P -- ETH --> VIP & EGG & NFT & TP
    FEED -. price .-> VIP & EGG & NFT
    TP -- "97 %" --> SELL
    VIP & EGG & NFT & TP -- "sweep()" --> REV
    REV -- "buyback()" --> RT
    SRV -. "reads vipUntil, packsOf, tokensOf, status" .-> Ink
    SRV -. "signs listings (EIP-712)" .-> P
    KEEP -. "sweep, release, buyback" .-> REV
```

## Who does what

| Part | Its job | Power it has on chain |
|---|---|---|
| **Player** | pays a contract from their own wallet | none beyond their own purchases |
| **Game server** | reads the contracts and grants perks, eggs or items | holds the `signer` key: decides which listings can be bought, and may cancel one |
| **Keeper** | runs the money through the split every 30 minutes | may call `buyback`, up to `maxBuyback` each time |
| **Owner** | sets prices, wallets, splits and pauses | owns `ElyfishRevenue`, which owns the other four |

## A purchase from start to end

1. The site calls `quote` (or `ethPrice` for a skin) and adds 1 % in case the rate moves.
2. The player confirms. The contract checks the price again, records the purchase and sends back whatever was above it.
3. The game server reads the contract and grants what was bought. A pack of eggs is credited once, in the same database
   transaction as the player's save.
4. The keeper calls `sweep()`. The ETH moves into `ElyfishRevenue` and is booked to each side as it arrives.
5. `release()` pays the platform and community wallets. `buyback()` buys the game token and burns it.

Steps 4 and 5 don't delay the player. If the keeper stopped, anyone could call `sweep()` and `release()`; the buyback
would wait for the owner or a keeper.

## How ETH is divided

| Comes from | Split | Platform | Community | Buyback and burn |
|---|---|---|---|---|
| VIP, pet eggs, skins | 0 | 30 | 30 | 40 |
| Trading post fee | 1 | 1 | 0 | 2 |
| Any other sender | 0 | 30 | 30 | 40 |

Splits are stored as parts, so `1 : 0 : 2` of the 3 % fee is 1 % of the sale for the platform and 2 % for the buyback.
Rounding dust goes to the platform side.

## Why the pieces are separate

Each paid contract is small and can be tested, paused or replaced alone. `ElyfishRevenue` learns about a new one through
`setSource`, which stores the function that pulls its ETH and the split it uses, so a new product needs no change to the
split contract. `handOver` lets a contract move to a new owner and pulls its remaining ETH through the split first.
