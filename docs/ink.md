# Elyfish on Ink

Ink is an Ethereum layer 2 from the team behind Kraken, built on the OP Stack. Gas is paid in ETH, a block arrives every
second, and Solidity contracts run without changes.

## Networks

| | Ink Sepolia (now) | Ink (mainnet, planned) |
|---|---|---|
| Chain id | `763373` | `57073` |
| RPC | `https://rpc-gel-sepolia.inkonchain.com` | `https://rpc-gel.inkonchain.com` |
| Explorer | [explorer-sepolia.inkonchain.com](https://explorer-sepolia.inkonchain.com) | [explorer.inkonchain.com](https://explorer.inkonchain.com) |
| Currency | test ETH ([faucet](https://faucet.inkfnd.com)) | ETH |
| ETH / USD feed | RedStone `0xb4fe9028A4D4D8B3d00e52341F2BB0798860532C` | RedStone `0xe5867B1d421f0b52697F16e2ac437e87d66D5fbF` |

The public RPC answers `eth_getLogs` for at most 1,000 blocks at a time, about 17 minutes of Ink. Page through longer
ranges, or read the view functions, which were written so that nobody has to scan logs.

## Why Ink

- **Block time.** One block a second keeps a purchase inside the flow of a game.
- **ETH for everything.** Players pay for goods and gas in one currency.
- **A push-style price feed.** RedStone's feed has Chainlink's `AggregatorV3Interface`, so the contracts need no special
  code for it.
- **The same EVM.** The contracts are compiled for `paris`, without `PUSH0`, and run on Ink as they are.

What the chain does not fix: Ink is a
[Stage 1 rollup](https://l2beat.com/scaling/projects/ink) with a single sequencer, and its contracts can be upgraded by a
council. The feed is a third party too. The contracts refuse an old or non-positive price, so a dead feed stops sales
and touches no funds.

## Deploy

You need [Foundry](https://book.getfoundry.sh/getting-started/installation) and a little test ETH.

```bash
git clone https://github.com/Elyfish-Labs/contract && cd contract
forge install foundry-rs/forge-std@v1.17.0 OpenZeppelin/openzeppelin-contracts@v5.4.0 --no-git
forge test

# try it first: nothing is sent
forge script script/DeployAll.s.sol --rpc-url ink_sepolia --sender 0xYOUR_ADDRESS

# for real: forge asks for the key and stores it nowhere
forge script script/DeployAll.s.sol --rpc-url ink_sepolia --sender 0xYOUR_ADDRESS --interactives 1 \
  --broadcast --verify --verifier blockscout --verifier-url https://explorer-sepolia.inkonchain.com/api/
```

`DeployAll` refuses any chain except Ink Sepolia. It deploys the four paid contracts, a stand-in token and router, and
the revenue split, then hands the four to the split.

| Variable | Default | Meaning |
|---|---|---|
| `SIGNER` | the Elyfish listing signer | who may sign trading post listings |
| `KEEPER` | the Elyfish keeper | who may run buybacks |
| `PLATFORM`, `COMMUNITY` | the Elyfish wallets | who receives the two 30 % shares |
| `FEED` | RedStone on Ink Sepolia | the ETH / USD feed |
| `STALENESS` | 7 days | the oldest price accepted, in seconds |
| `MAX_BUYBACK` | 0.03 ETH | the most one buyback spends, in wei |

Set your own `SIGNER`, `KEEPER`, `PLATFORM` and `COMMUNITY` in a fork. The defaults belong to Elyfish.

## Mainnet

Mainnet goes one contract at a time, with the other scripts in [`script/`](../script), after an outside audit. The
stand-in token and router are replaced by $ELYFISH and its launchpad's router, and the owner becomes a multisig or a
hardware wallet.
