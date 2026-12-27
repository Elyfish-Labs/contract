# Security

The contracts have **not been audited** by an outside firm. They run on Ink mainnet and hold real ETH.

## What each key can do

| Key | Can | Can't |
|---|---|---|
| **Owner** | change prices, wallets and splits; grant VIP and eggs; pause sales; choose the router; hand a contract to a new owner | call a paid contract's withdraw through `exec`; change the trading fee; change the order of the skin sales; take ETH owed to a seller |
| **Keeper** | run buybacks up to `maxBuyback` | withdraw ETH, or change any setting |
| **Listing signer** | decide which listings can be bought; cancel one | move ETH |
| **Anyone** | call `sweep`, `sweepOne`, `release`, `burnHeld` | |

The owner's powers are real. An owner who changes `setWallets` or `setSplit` changes where future revenue goes, and
`handOver` can move a contract out of the split. Each of these emits an event, so it can't happen unseen, but there is no
timelock. The owner on mainnet is a single wallet today, so its key is the largest single risk. A multisig would lower it.

## Built-in protections

- `Ownable2Step` everywhere: a new owner has to accept.
- `ReentrancyGuard` on the functions that move ETH out, with state written before the transfer.
- Prices need a positive and recent feed answer, and every USD price has a hard cap.
- Overpayment is returned in the same transaction.
- A seller or wallet that refuses ETH can't block anyone else. Its money stays booked.
- Buybacks need a minimum output, have a cap, and check the balance that arrived.

## Known trade-offs

- **Staleness.** Mainnet accepts a price up to 3 hours old. A large move in ETH that the feed has not written yet can
  make a purchase a little cheap or dear.
- **The skin order** is shuffled from the deployment block, which the deployer can influence before the contract exists.
- **NFT metadata** sits on a CDN and can be updated by the owner.
- **Game items** are held by the game server while listed. The contract can't force their delivery.

## Tests

`forge test` runs 204 tests: 151 unit, 29 fuzz with 2,000 runs each, and 24 invariants with 16,384 random calls each. Six
of them need a fork (`LiveCheck` and `SwapRouterFork`). Line coverage without the swap router is 99.84 %. The invariants that matter most:

- The revenue contract's balance equals what is booked.
- Each side received exactly its share, and all bought tokens were burned.
- The trading post holds its fees plus what sellers are owed.
- A listing moves once, from open to sold or cancelled.
- Nobody's VIP runs more than a year ahead.
- No skin is minted outside its week, and two skins are on sale at any time.

The full tables are in the [main README](../README.md#test-results).

## Report a problem

Please tell the team privately on [Discord](https://discord.gg/GENh6J4g93) and give us time to fix it before you publish.
Don't open a public issue for a vulnerability.
