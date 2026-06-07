# ERC-7399 Flash Loans for Uniswap v4

[ERC-7399](https://eips.ethereum.org/EIPS/eip-7399) flash lender wrapper backed by Uniswap v4 PoolManager flash accounting.

## Contract

- [`src/UniV4ERC7399FlashLoan.sol`](src/UniV4ERC7399FlashLoan.sol)

The wrapper uses `PoolManager.unlock` to:

1. `take` tokens from the PoolManager to the loan receiver
2. call the ERC-7399 borrower callback
3. require repayment to the PoolManager
4. `settle` the PoolManager accounting

Fees are currently `0`.

## Build

```sh
forge build
```

## Test

```sh
forge test
```

The fork test requires:

```sh
export MAINNET_RPC_URL=<ethereum-mainnet-rpc-url>
export MAINNET_FORK_BLOCK=25264291
forge test --match-path test/UniV4ERC7399FlashLoanFork.t.sol -vvv
```

## Deploy

```sh
forge script script/DeployUniV4ERC7399FlashLoan.s.sol \
  --sig "run(address)" \
  <pool-manager> \
  --rpc-url <rpc-url> \
  --broadcast
```

Ethereum mainnet Uniswap v4 PoolManager:

```text
0x000000000004444c5dc75cB358380D2e3dE08A90
```
