# BitOracle 

A decentralized prediction market protocol built on Stacks, secured by Bitcoin's finality.

## Overview

BitOracle enables users to create and participate in prediction markets on any future event. By leveraging Clarity smart contracts and Bitcoin's security, BitOracle provides a trustless platform for forecasting outcomes and profiting from accurate predictions.

## Features

- **Bitcoin-Secured**: Built on Stacks, inheriting Bitcoin's security guarantees
- **Trustless Resolution**: Designated resolvers determine outcomes on-chain
- **Multi-Outcome Markets**: Support for binary and multi-choice predictions
- **Transparent Payouts**: Automatic payout calculations based on pool distribution
- **Low Fees**: Only 2% platform fee (configurable)
- **Immutable History**: All predictions and outcomes permanently recorded

## How It Works

1. **Market Creation**: Anyone can create a prediction market by specifying:
   - Question and description
   - Possible outcomes
   - End block for betting
   - Resolution block
   - Designated resolver

2. **Placing Bets**: Users stake STX tokens on their predicted outcome before the market closes

3. **Resolution**: After the market end block, the designated resolver submits the correct outcome

4. **Claiming Winnings**: Winners claim their proportional share of the total pool (minus platform fee)

## Smart Contract Functions

### Read-Only Functions

- `get-market` - Retrieve market details
- `get-outcome` - Get outcome information and total staked
- `get-user-position` - Check user's stake on a specific outcome
- `has-claimed` - Verify if user has claimed winnings
- `calculate-payout` - Calculate potential winnings for a user

### Public Functions

- `create-market` - Create a new prediction market
- `place-bet` - Stake STX on an outcome
- `resolve-market` - Submit the winning outcome (resolver only)
- `claim-winnings` - Claim winnings after resolution
- `close-market` - Manually close betting period
- `set-platform-fee` - Update platform fee (owner only)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Node.js](https://nodejs.org/) (v16 or higher)

### Setup

```bash
# Clone the repository
git clone https://github.com/mandystella/BitOracle-.git
cd bitoracle

# Initialize Clarinet project (if not already done)
clarinet integrate

# Check contract syntax
clarinet check

# Run tests
clarinet test
```

## Usage Examples

### Creating a Market

```clarity
(contract-call? .bitoracle create-market
  "Will Bitcoin reach $100k by end of 2025?"
  "Bitcoin (BTC) price prediction for year-end 2025"
  u52560  ;; end-block (approximately 1 year)
  u52660  ;; resolution-block
  (list "Yes" "No")
  'ST1RESOLVER123...  ;; resolver address
)
```

### Placing a Bet

```clarity
(contract-call? .bitoracle place-bet
  u0  ;; market-id
  u0  ;; outcome-id (0 = Yes)
  u1000000  ;; 1 STX (in microSTX)
)
```

### Resolving a Market

```clarity
(contract-call? .bitoracle resolve-market
  u0  ;; market-id
  u0  ;; winning outcome-id
)
```

### Claiming Winnings

```clarity
(contract-call? .bitoracle claim-winnings u0)
```

## Market Lifecycle

```
┌─────────────┐     ┌──────────────┐     ┌──────────────┐     ┌─────────────┐
│   Created   │ --> │     Open     │ --> │   Resolved   │ --> │   Claimed   │
│             │     │ (Betting)    │     │  (Outcome)   │     │ (Winnings)  │
└─────────────┘     └──────────────┘     └──────────────┘     └─────────────┘
   Market Setup      Users Place Bets     Resolver Acts       Winners Claim
```

## Security Considerations

- **Resolver Trust**: Markets depend on designated resolvers to submit accurate outcomes
- **Block Timing**: End and resolution blocks should allow sufficient time for participation and resolution
- **Smart Contract Audits**: This contract should be audited before mainnet deployment
- **Front-Running**: Consider MEV implications when designing high-value markets