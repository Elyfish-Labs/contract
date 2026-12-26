# ElyfishSkins

The Elyfish Collection: 10,000 ERC-721 tokens in 42 skins, 28 for rods and 14 for bobbers.
[Source](../../src/ElyfishSkins.sol) · [Mint page](https://elyfish.xyz/mint)

Each skin owns a fixed block of token ids, so an id alone tells you its skin, rarity and serial number, minted or not.

| Rarity | Id | Price | Skins | Tokens |
|---|---|---|---|---|
| Common | 0 | $2 | 1 | 800 |
| Uncommon | 1 | $5 | 15 | 5,250 |
| Rare | 2 | $10 | 7 | 2,100 |
| Epic | 3 | $20 | 9 | 1,350 |
| Legendary | 4 | $50 | 10 | 500 |

## Two skins a week

Time runs in rounds of one week from the launch. Two skins are on sale in each round, one legendary and one epic in the
first. The constructor shuffles the order once, and `launch`, `period`, `perRound` and `cycle` are immutable, so nobody
can change it afterwards. After 21 rounds the order starts again and unsold skins come back.

The shuffle is seeded by the deployment block. Whoever deploys could in theory try several times and keep an order they
like. After deployment the whole order is fixed and can be worked out by anyone.

## Buy

`mint(skinId, quantity)` payable: 1 to 20 tokens of a skin that is on sale. Change goes back to the buyer.

## Read

| Function | Returns |
|---|---|
| `onSale()` | The skins on sale and when the round ends |
| `ethPrice(skinId, quantity)` | The cost now in wei, rounded up |
| `allSkins()`, `skin(skinId)`, `skinCount()` | Kind, rarity, first token id, supply and minted count |
| `remaining(skinId)`, `isOpen(skinId)`, `round()` | Tokens left, whether it is on sale, the current round |
| `tokensOf(wallet)` | Every token the wallet holds. Made for `eth_call`; it is too costly inside a transaction |
| `skinOfToken(tokenId)` | The skin and serial number of any id from 1 to 10,000 |
| `tokenURI(tokenId)`, `contractURI()` | Metadata for the token and the collection |

## Owner

`reserveMint(to, skinId, quantity)` mints for free from the same supply, and only skins that are on sale. The rest are
settings: `setPrice(rarity, usd)`, `setPriceFeed`, `setBaseURI`, `setContractURI`, `refreshMetadata(from, to)`,
`setRoyalty(receiver, bps)`, `pause()`, `unpause()`, `withdraw(to)`.

Metadata is hosted on the game's CDN and can be updated, including the in-game bonuses listed in it. Skin, rarity and
serial number come from the contract and can't.

## Standards

ERC-721, ERC-2981 royalties (5 % at deployment, 10 % at most), ERC-4906 metadata refresh, ERC-7572 `contractURI`.

## Events and errors

Events: `SkinsMinted`, `PriceSet`, `PriceFeedSet`, `BaseURISet`, `ContractURIUpdated`, `Withdrawn`, and the ERC-721 and
ERC-4906 ones.

| Error | Meaning |
|---|---|
| `NotOnSale(skinId)` | It is not this skin's week |
| `SoldOut(skinId, left)` | Fewer tokens are left than you asked for |
| `Underpaid(cost, sent)` | Not enough ETH |
| `BadQuantity(quantity)` | 0 or more than 20 |
| `NotStarted()` | `round()` was called before the launch |
| `BadPrice()`, `StalePrice(updatedAt)` | The feed's answer can't be used |
