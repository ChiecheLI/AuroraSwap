# AuroraSwap

A decentralized exchange protocol built on the Stacks blockchain, secured by Bitcoin finality. AuroraSwap implements a constant-product automated market maker (AMM) for trustless token swaps.

## Overview

AuroraSwap enables users to:
- Initialize liquidity pools for any token pair
- Provide liquidity and earn trading fees
- Execute token swaps with slippage protection
- Remove liquidity and claim proportional pool shares

## Features

### Liquidity Pools
- **Permissionless Creation**: Anyone can initialize a new pool for any token pair
- **Constant Product Formula**: Uses the x*y=k pricing model for predictable swap rates
- **0.3% Trading Fee**: Accrues to liquidity providers

### Liquidity Management
- **Add to Pool**: Supply token pairs to earn AURORA tokens
- **Remove from Pool**: Burn AURORA tokens to withdraw proportional assets
- **Slippage Protection**: Minimum output parameters prevent unfavorable trades

### Swap Functions
- **Bidirectional Swaps**: Trade token-first for token-second or vice versa
- **Estimate System**: Estimate swap outputs before execution
- **MEV Protection**: Slippage limits guard against front-running

## Architecture

### State Variables
- `pool-id-nonce`: Tracks total number of pools created

### Data Maps
- `aurora-pools`: Stores pool metadata and token reserves
- `aurora-holdings`: Tracks AURORA token holdings per liquidity provider
- `pool-directory`: Maps token pairs to pool IDs

### Key Functions

#### Read-Only
- `get-pool`: Retrieve pool data by ID
- `get-aurora-holding`: Check AURORA token holding for a liquidity provider
- `lookup-pool`: Look up pool ID by token pair
- `calculate-output`: Calculate swap output with fees applied
- `estimate-output`: Estimate swap result before execution

#### Public
- `initialize-pool`: Initialise a new liquidity pool with seed amounts
- `add-to-pool`: Deposit assets and mint AURORA tokens
- `remove-from-pool`: Burn AURORA tokens and withdraw assets
- `exchange-first-for-second`: Execute token-first to token-second swap
- `exchange-second-for-first`: Execute token-second to token-first swap

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u300 | err-unauthorized | Caller lacks required permissions |
| u301 | err-paused | Contract operations are paused |
| u302 | err-insufficient-liquidity | Pool lacks sufficient reserves |
| u303 | err-invalid-value | Invalid calculation result |
| u304 | err-slippage-exceeded | Output below minimum threshold |
| u305 | err-zero-amount | Zero amount provided |
| u306 | err-pool-exists | Pool already exists for token pair |
| u307 | err-pool-not-found | Pool does not exist |
| u308 | err-insufficient-balance | Insufficient AURORA token balance |

## Usage Examples

### Initializing a Pool
```clarity
(contract-call? .auroraswap initialize-pool
  'SP2..token-first
  'SP2..token-second
  u1000000
  u1000000)
```

### Adding Liquidity
```clarity
(contract-call? .auroraswap add-to-pool
  u0        ;; pool-id
  u500000   ;; amount-first
  u500000   ;; amount-second
  u1000)    ;; min-aurora
```

### Swapping Tokens
```clarity
(contract-call? .auroraswap exchange-first-for-second
  u0        ;; pool-id
  u10000    ;; amount-in
  u9500)    ;; min-out
```

### Removing Liquidity
```clarity
(contract-call? .auroraswap remove-from-pool
  u0       ;; pool-id
  u5000    ;; aurora-burned
  u4900    ;; min-first
  u4900)   ;; min-second
```

## Security Considerations

- Always use minimum output parameters to guard against slippage
- Verify pool data before executing large trades
- Large swaps may experience significant price impact
- Liquidity providers may be exposed to impermanent loss

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Security**: Bitcoin-anchored
- **Fee**: 0.3% per swap to liquidity providers
- **Pricing Model**: Constant product (x*y=k)
- **LP Token**: AURORA

## Development

### Prerequisites
- Clarinet CLI
- Stacks wallet
- Node.js (for testing)

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```