# Integration guide

The examples use [viem](https://viem.sh) and Foundry's `cast`. Contract addresses are in the
[main README](../README.md#deployments).

```bash
export RPC=https://rpc-gel-sepolia.inkonchain.com
```

## Is this wallet VIP?

```bash
cast call $VIP "isVip(address)(bool)" 0xWALLET --rpc-url $RPC
cast call $VIP "vipUntil(address)(uint64)" 0xWALLET --rpc-url $RPC
```

## Set up viem

```js
import { createPublicClient, createWalletClient, custom, http, parseAbi } from 'viem';
import { inkSepolia } from 'viem/chains';

const client = createPublicClient({ chain: inkSepolia, transport: http() });
const wallet = createWalletClient({ chain: inkSepolia, transport: custom(window.ethereum) });
const [account] = await wallet.requestAddresses();
```

## Buy a pack of eggs

Ask for the price, add 1 % because the rate may move before your transaction lands, and send it. The contract returns
what is left over.

```js
const eggsAbi = parseAbi([
  'function quote(uint256 packs) view returns (uint256)',
  'function buy(uint256 packs) payable',
  'function packsOf(address) view returns (uint256)',
  'error Underpaid(uint256 cost, uint256 sent)',
  'error StalePrice(uint256 updatedAt)',
]);

const cost = await client.readContract({ address: EGGS, abi: eggsAbi, functionName: 'quote', args: [1n] });
const { request } = await client.simulateContract({
  account, address: EGGS, abi: eggsAbi, functionName: 'buy', args: [1n], value: (cost * 101n) / 100n,
});
const hash = await wallet.writeContract(request);
await client.waitForTransactionReceipt({ hash });
```

VIP works the same way with `quote(periods)` and `buy(periods)`. For a skin, use `ethPrice(skinId, quantity)` and
`mint(skinId, quantity)`.

`simulateContract` runs the call first, so a refusal arrives as a named error before the wallet opens.

## Which skins are on sale?

```js
const skinsAbi = parseAbi(['function onSale() view returns (uint256[] skinIds, uint256 closesAt)']);
const [skinIds, closesAt] = await client.readContract({ address: SKINS, abi: skinsAbi, functionName: 'onSale' });
```

## Sign and check a trading post listing

Only the contract's `signer` can make a listing that sells. In your own deployment, sign it like this on the server:

```js
const listing = { id: 1n, seller, price: 10_000_000_000_000_000n, expiry: BigInt(Math.floor(Date.now() / 1000) + 3 * 86400) };

const signature = await signer.signTypedData({
  domain: { name: 'Elyfish Trading Post', version: '1', chainId: 763373, verifyingContract: POST },
  types: { Listing: [
    { name: 'id', type: 'uint256' },
    { name: 'seller', type: 'address' },
    { name: 'price', type: 'uint256' },
    { name: 'expiry', type: 'uint64' },
  ] },
  primaryType: 'Listing',
  message: listing,
});
```

`isBuyable(listing, signature)` tells you whether `buy` would accept it right now. After a sale, `status(id)` is `1` and
`buyerOf(id)` is the buyer. Wait for a few blocks before you hand over anything valuable.

## Move the money along

Anyone may do this, and it only costs gas:

```bash
cast send $REVENUE "sweep()" --rpc-url $RPC --interactive
cast send $REVENUE "release()" --rpc-url $RPC --interactive
```

To follow the split, listen to `Received(from, split, amount, toPlatform, toCommunity, toBuyback)` on `ElyfishRevenue`.
