# Green Perpetual

A decentralized perpetual swap smart contract for carbon credit trading on the Stacks blockchain, featuring automated funding rate mechanisms and collateralized positions.

## Overview

Green Perpetual enables traders to take long or short positions on carbon credits without expiration dates through perpetual swaps. The contract implements a funding rate mechanism that balances long and short positions, ensuring market equilibrium. Built with Clarity on the Stacks blockchain, it provides secure, transparent, and efficient carbon credit derivatives trading.

## Features

- **Perpetual Swaps**: Trade carbon credits with no expiration dates
- **Long and Short Positions**: Support for both bullish and bearish market views
- **Funding Rate Mechanism**: Automated funding payments between long and short positions based on market imbalance
- **Collateral Management**: Deposit and withdraw STX as collateral for positions
- **Leverage Trading**: Up to 10x leverage with risk management controls
- **Liquidation System**: Automated liquidation of undercollateralized positions with liquidator rewards
- **Position Tracking**: Real-time unrealized PnL and funding payment calculations
- **Protocol Fees**: Configurable fee structure for sustainable protocol operations
- **Open Interest Monitoring**: Track total long and short positions in the market

## Technical Specifications

### Blockchain
- **Platform**: Stacks Blockchain
- **Smart Contract Language**: Clarity (Version 3)
- **Token Standard**: STX (native Stacks token for collateral)

### Contract Parameters

#### Precision
- Price precision: 6 decimals (1,000,000)
- Funding rate precision: 9 decimals (1,000,000,000)

#### Risk Parameters
- **Liquidation Ratio**: 80% (positions liquidated when collateral falls below 80% of required maintenance)
- **Maintenance Margin**: 20% (minimum margin required to maintain positions)
- **Maximum Leverage**: 10x
- **Default Protocol Fee**: 0.3% (30 basis points)

#### Funding Rate
- **Interval**: 24 hours (86,400 seconds)
- **Calculation**: Based on long/short open interest imbalance
- **Direction**: Long positions pay shorts when rate is positive, vice versa when negative

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action restricted to contract owner |
| u101 | err-not-found | Position or resource not found |
| u102 | err-insufficient-collateral | Insufficient collateral for operation |
| u103 | err-invalid-position | Invalid position state |
| u104 | err-position-exists | Position already exists for trader |
| u105 | err-invalid-amount | Invalid amount specified |
| u106 | err-liquidation-threshold | Position below liquidation threshold |
| u107 | err-unauthorized | Unauthorized access attempt |
| u108 | err-funding-rate-error | Error in funding rate calculation |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Git](https://git-scm.com/)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd green-perpetual
```

2. Navigate to the contract directory:
```bash
cd green-perpetual_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify installation:
```bash
clarinet --version
```

### Running Tests

Execute the test suite:
```bash
npm test
```

Or use Clarinet directly:
```bash
clarinet test
```

## Usage Examples

### Depositing Collateral

Before opening positions, deposit STX as collateral:

```clarity
(contract-call? .green-perpetual deposit-collateral u10000000)
;; Deposits 10 STX (10,000,000 micro-STX)
```

### Opening a Long Position

Open a long position on carbon credits:

```clarity
(contract-call? .green-perpetual open-position
    u5000000      ;; Size: 5 carbon credits
    true          ;; is-long: true for long position
    u2000000      ;; Collateral: 2 STX
)
```

### Opening a Short Position

Open a short position on carbon credits:

```clarity
(contract-call? .green-perpetual open-position
    u3000000      ;; Size: 3 carbon credits
    false         ;; is-long: false for short position
    u1500000      ;; Collateral: 1.5 STX
)
```

### Checking Position Details

View your current position:

```clarity
(contract-call? .green-perpetual get-position tx-sender)
```

### Checking Unrealized PnL

Calculate current profit or loss:

```clarity
(contract-call? .green-perpetual get-unrealized-pnl tx-sender)
```

### Closing a Position

Close your position and realize PnL:

```clarity
(contract-call? .green-perpetual close-position)
```

### Withdrawing Collateral

Withdraw available collateral:

```clarity
(contract-call? .green-perpetual withdraw-collateral u5000000)
;; Withdraws 5 STX if sufficient collateral available
```

### Checking Funding Rate

View the current funding rate:

```clarity
(contract-call? .green-perpetual get-current-funding-rate)
```

### Liquidating Positions

Anyone can liquidate undercollateralized positions and earn rewards:

```clarity
(contract-call? .green-perpetual liquidate-position 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Liquidates the specified trader's position if eligible
```

## Contract Functions Documentation

### Read-Only Functions

#### `get-position`
```clarity
(define-read-only (get-position (trader principal)))
```
Returns the position details for a specific trader including size, collateral, entry price, direction, and funding information.

#### `get-collateral-balance`
```clarity
(define-read-only (get-collateral-balance (user principal)))
```
Returns the collateral balance available for a user.

#### `get-carbon-credit-price`
```clarity
(define-read-only (get-carbon-credit-price))
```
Returns the current carbon credit price in micro-STX.

#### `get-current-funding-rate`
```clarity
(define-read-only (get-current-funding-rate))
```
Returns the current funding rate (positive when longs pay shorts, negative when shorts pay longs).

#### `get-open-interest`
```clarity
(define-read-only (get-open-interest))
```
Returns total long and short open interest in the market.

#### `calculate-position-value`
```clarity
(define-read-only (calculate-position-value (size uint) (price uint)))
```
Calculates the total value of a position given size and price.

#### `get-unrealized-pnl`
```clarity
(define-read-only (get-unrealized-pnl (trader principal)))
```
Calculates the unrealized profit or loss for a trader's position based on current market price.

#### `calculate-funding-payment`
```clarity
(define-read-only (calculate-funding-payment (trader principal)))
```
Calculates the accumulated funding payment for a position since the last settlement.

#### `is-liquidatable`
```clarity
(define-read-only (is-liquidatable (trader principal)))
```
Checks if a position is eligible for liquidation based on collateral ratio.

### Public Functions

#### `deposit-collateral`
```clarity
(define-public (deposit-collateral (amount uint)))
```
Deposits STX as collateral into the contract. Amount must be greater than zero.

**Parameters:**
- `amount`: Amount of micro-STX to deposit

**Returns:** New collateral balance

#### `withdraw-collateral`
```clarity
(define-public (withdraw-collateral (amount uint)))
```
Withdraws collateral from the contract. Ensures sufficient margin remains if a position is open.

**Parameters:**
- `amount`: Amount of micro-STX to withdraw

**Returns:** Remaining collateral balance

#### `open-position`
```clarity
(define-public (open-position (size uint) (is-long bool) (collateral-amount uint)))
```
Opens a new perpetual position. Only one position per trader is allowed.

**Parameters:**
- `size`: Position size in carbon credits (with precision)
- `is-long`: true for long position, false for short
- `collateral-amount`: Amount of collateral to allocate from balance

**Returns:** Success boolean

**Validations:**
- No existing position
- Sufficient collateral balance
- Leverage does not exceed 10x
- Meets minimum margin requirements

#### `close-position`
```clarity
(define-public (close-position))
```
Closes the trader's position, settling PnL and funding payments.

**Returns:** Final settlement amount returned to collateral balance

**Settlement includes:**
- Unrealized PnL (profit or loss)
- Accumulated funding payments
- Protocol fees deduction

#### `update-funding-rate`
```clarity
(define-public (update-funding-rate))
```
Updates the funding rate based on current long/short open interest imbalance. Can be called by anyone.

**Returns:** New funding rate

**Formula:** `(long_OI - short_OI) / total_OI`

#### `liquidate-position`
```clarity
(define-public (liquidate-position (trader principal)))
```
Liquidates an undercollateralized position. Liquidator receives 10% of remaining collateral as reward.

**Parameters:**
- `trader`: Principal address of the trader to liquidate

**Returns:** Liquidation reward amount

### Administrative Functions

#### `update-carbon-credit-price`
```clarity
(define-public (update-carbon-credit-price (new-price uint)))
```
Updates the carbon credit price oracle. Restricted to contract owner.

**Parameters:**
- `new-price`: New price in micro-STX per carbon credit

**Note:** In production, this should be replaced with a decentralized price oracle.

#### `set-protocol-fee-rate`
```clarity
(define-public (set-protocol-fee-rate (new-rate uint)))
```
Updates the protocol fee rate. Restricted to contract owner.

**Parameters:**
- `new-rate`: New fee rate (e.g., 30 for 0.3%, max 1000 for 10%)

#### `withdraw-fees`
```clarity
(define-public (withdraw-fees (amount uint)))
```
Withdraws accumulated protocol fees. Restricted to contract owner.

**Parameters:**
- `amount`: Amount of fees to withdraw

## Deployment Guide

### Local Deployment (Devnet)

1. Start the Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .green-perpetual get-carbon-credit-price)
```

3. The contract is automatically deployed in the console environment.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply --network testnet
```

3. Verify deployment:
```bash
clarinet deployments check --network testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Thoroughly test on testnet before mainnet deployment

3. Deploy to mainnet:
```bash
clarinet deployments apply --network mainnet
```

4. Verify the deployment on a Stacks explorer

### Post-Deployment Configuration

After deployment, the contract owner should:

1. Set initial carbon credit price:
```clarity
(contract-call? .green-perpetual update-carbon-credit-price u1000000)
```

2. Configure protocol fee rate (if different from default 0.3%):
```clarity
(contract-call? .green-perpetual set-protocol-fee-rate u30)
```

3. Initialize funding rate:
```clarity
(contract-call? .green-perpetual update-funding-rate)
```

## Security Notes

### Auditing
- This contract has not undergone a professional security audit
- Conduct a thorough audit before mainnet deployment
- Test extensively on testnet with real-world scenarios

### Known Considerations

1. **Price Oracle Centralization**: The current implementation uses an owner-controlled price oracle. For production:
   - Integrate with a decentralized oracle (e.g., RedStone, Pyth)
   - Implement multi-signature controls for price updates
   - Add price deviation limits and circuit breakers

2. **Liquidation Incentives**:
   - 10% liquidation reward may need adjustment based on market conditions
   - Monitor for potential manipulation of liquidations
   - Consider implementing a liquidation delay mechanism

3. **Funding Rate Mechanism**:
   - Funding rates are calculated based on block height rather than real time
   - Large positions could manipulate funding rates
   - Consider implementing rate caps or dampening mechanisms

4. **Single Position Limit**:
   - Each trader can only hold one position at a time
   - This design simplifies accounting but limits trading strategies
   - Consider if your use case requires multiple simultaneous positions

5. **Leverage Limits**:
   - Maximum 10x leverage helps limit risk
   - Maintenance margin set at 20%
   - Monitor market volatility and adjust parameters if needed

6. **STX Transfer Risks**:
   - All collateral operations use STX transfers
   - Ensure proper error handling for failed transfers
   - Test withdrawal mechanisms thoroughly

### Best Practices for Users

- Start with small positions to understand the mechanism
- Monitor your maintenance margin regularly
- Account for funding rate payments in your P&L calculations
- Set up alerts for liquidation risk
- Understand that high leverage amplifies both gains and losses
- Never use more collateral than you can afford to lose

### Recommendations for Production

1. Implement emergency pause functionality
2. Add time-weighted average price (TWAP) for oracle updates
3. Implement position size limits to prevent market manipulation
4. Add comprehensive event logging for all state changes
5. Create a governance mechanism for parameter updates
6. Implement insurance fund for socialized losses
7. Add circuit breakers for extreme price movements
8. Consider implementing partial position closures

## Contract Architecture

### Data Structures

**Positions Map:**
- Tracks individual trader positions
- Stores size, collateral, entry price, direction, and funding data

**Collateral Balances Map:**
- Manages user collateral deposits separate from active positions
- Enables flexible collateral management

**Funding Rate History Map:**
- Records historical funding rates and open interest
- Enables analysis and transparency

### State Variables

- `funding-rate-interval`: Time between funding settlements
- `current-funding-rate`: Active funding rate
- `last-funding-timestamp`: Last funding rate update
- `total-long-positions`: Aggregate long open interest
- `total-short-positions`: Aggregate short open interest
- `carbon-credit-price`: Current oracle price
- `protocol-fee-rate`: Fee percentage for operations
- `accumulated-fees`: Protocol revenue

## License

This project is provided as-is for educational and development purposes. Ensure you have appropriate licenses for production use.

## Contributing

Contributions are welcome. Please:
1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with a clear description

## Support

For questions, issues, or contributions, please open an issue in the repository.

## Disclaimer

This smart contract is provided for educational purposes. Use at your own risk. Cryptocurrency trading, including perpetual swaps, involves substantial risk of loss. Always conduct thorough testing and auditing before deploying to mainnet with real funds.
