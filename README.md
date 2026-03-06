## Vault Factory (CREATE2) - Minimal

This repo contains:

- `src/Vault.sol`
  - Per-token vault.
  - Accepts only one ERC20 token.
  - Tracks each user deposit and total liquidity.
- `src/vaultFactory.sol`
  - Deploys one vault per token with `CREATE2`.
  - `createVaultAndDeposit(token, amount)`:
    - deploys vault if needed,
    - mints NFT on first deployment,
    - deposits token liquidity.
- `src/VaultNFT.sol`
  - Minimal onchain NFT for vault deployment.
  - `tokenURI` returns fully onchain JSON + SVG.
  - SVG includes vault/token details and deposit info.
- `test/VaultFactory.t.sol`
  - Mainnet fork tests using real tokens:
    - USDC: `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`
    - DAI: `0x6B175474E89094C44Da98b954EedeAC495271d0F`

## Run

1. Set RPC URL:

```bash
export MAINNET_RPC_URL="https://your-mainnet-rpc"
```

2. Run tests on fork:

```bash
forge test -vv
```
