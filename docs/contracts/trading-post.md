# ElyfishTradingPost

Players sell game items and diamonds to each other for ETH. The items stay in the game; this contract settles the
payment and records the sale. [Source](../../src/ElyfishTradingPost.sol)

```mermaid
sequenceDiagram
    actor S as Seller
    participant G as Game server
    actor B as Buyer
    participant T as ElyfishTradingPost
    S->>G: list 3 tuna for 0.01 ETH
    G->>G: take the fish into escrow
    G-->>B: listing + EIP-712 signature
    B->>T: buy(listing, signature) with 0.01 ETH
    T->>S: 0.0097 ETH
    T->>T: keep 0.0003 ETH as the fee
    G->>T: read status and buyerOf
    G-->>B: hand over the fish
```

Listing is free of gas, since the signature is made off chain. Cancelling on chain costs gas, because it has to make
that signature useless.

## The listing

```solidity
struct Listing {
    uint256 id;      // the game server's listing number
    address seller;  // who gets paid
    uint256 price;   // wei, for the whole lot
    uint64 expiry;   // unix seconds
}
```

EIP-712 domain: name `Elyfish Trading Post`, version `1`, the chain id and this contract's address.

## Functions

| Function | Who | What it does |
|---|---|---|
| `buy(listing, sig)` payable | anyone but the seller | Pays the seller 97 %, keeps 3 %, returns the change |
| `cancel(listing, sig)` | seller, signer or owner | Ends an open listing for good |
| `withdrawOwed()` | seller | Collects ETH that could not be sent at the time of the sale |

| Read | Returns |
|---|---|
| `status(id)` | 0 open (also a number never used), 1 sold, 2 cancelled |
| `buyerOf(id)`, `saleOf(id)` | The buyer, and the seller with the price |
| `isBuyable(listing, sig)` | Whether `buy` would accept it now |
| `purchaseCount(buyer)`, `purchasesOf(buyer, skip, count)` | What a wallet bought, newest first |
| `owed(seller)`, `totalOwed()`, `feesAccrued()` | Money the contract still holds, and for whom |
| `hashListing(listing)` | The digest the server signs |

Owner: `setSigner(signer)`, `pause()`, `unpause()`, `withdrawFees(to)`. A pause stops buying. Cancelling and
`withdrawOwed` keep working.

## Fixed limits

| Constant | Value |
|---|---|
| `FEE_BPS` | 300 (3 %), with no function to change it |
| `MIN_PRICE`, `MAX_PRICE` | 0.000001 ETH, 1,000,000 ETH |
| `MAX_RUN` | 30 days: a signature with a later expiry is refused |
| `PAYOUT_GAS` | 50,000 gas for the seller's payout |

If the seller's wallet refuses the payout or needs more gas, the sale still goes through and the ETH waits in `owed`.

## Trust

The signer decides which listings exist, so the buyer trusts the game server to hold the items and hand them over. The
contract makes sure that a listing sells at most once, for its signed price, before its expiry. Changing the signer
makes every older unsold listing impossible to buy or cancel here; the game then returns the items once they expire.

## Events and errors

Events: `Bought`, `Cancelled`, `Owed`, `OwedWithdrawn`, `FeesWithdrawn`, `SignerSet`.

Errors: `BadSignature()`, `NotOpen(id, status)`, `Expired(id, expiry)`, `TooLong(id, expiry)`, `OwnListing()`,
`BadPrice(price)`, `Underpaid(price, sent)`, `BadListing()`, `NotAllowed()`, `NothingOwed()`, `ZeroAddress()`,
`TransferFailed()`.
