# CryptoLend Protocol - Decentralized Lending Platform

A comprehensive DeFi lending and borrowing protocol built on Stacks blockchain, enabling users to lend assets for yield and borrow against collateral with automated liquidation protection.

## Overview

CryptoLend is a decentralized lending protocol that connects lenders seeking yield with borrowers needing liquidity. The protocol uses over-collateralization and automated liquidations to ensure lender capital protection while providing competitive rates for borrowers.

## Key Features

### For Lenders
- **Passive Income**: Earn interest on deposited assets
- **Automated Distribution**: Interest automatically calculated and distributed
- **Liquidity Control**: Withdraw funds when not actively borrowed
- **Risk Protection**: Over-collateralized loans protect against defaults

### For Borrowers  
- **Collateral-Based Lending**: Borrow against deposited collateral
- **Flexible Terms**: 30-day loan terms with extension options
- **Competitive Rates**: 5% base annual interest rate
- **Multiple Collateral Types**: Support for various asset types

### Protocol Safety
- **Liquidation Protection**: Automatic liquidation prevents bad debt
- **Health Monitoring**: Real-time loan health tracking
- **Reserve Fund**: Protocol reserves for additional security
- **Emergency Controls**: Admin pause functionality

## Protocol Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| **Loan Term** | 4,320 blocks (~30 days) | Standard loan duration |
| **Min Collateral Ratio** | 150% | Required collateral at loan creation |
| **Liquidation Threshold** | 120% | Ratio triggering liquidation |
| **Base Interest Rate** | 5% annually | Standard borrowing rate |
| **Liquidation Penalty** | 10% | Fee on liquidated collateral |
| **Min Loan Amount** | 10,000 tokens | Minimum borrowable amount |

## Getting Started

### For Lenders

1. **Provide Liquidity**:
```clarity
(contract-call? .cryptolend provide-liquidity u100000)  ;; Deposit 100k tokens
```

2. **Check Earnings**:
```clarity
(contract-call? .cryptolend get-interest-earned tx-sender)
```

3. **Claim Interest**:
```clarity
(contract-call? .cryptolend claim-interest)
```

4. **Withdraw Liquidity**:
```clarity
(contract-call? .cryptolend withdraw-liquidity u50000)  ;; Withdraw 50k tokens
```

### For Borrowers

1. **Deposit Collateral**:
```clarity
(contract-call? .cryptolend deposit-collateral u150000 "STX")  ;; 150k STX collateral
```

2. **Request Loan**:
```clarity
(contract-call? .cryptolend request-loan u100000 "STX")  ;; Borrow 100k against STX
```

3. **Check Loan Health**:
```clarity
(contract-call? .cryptolend get-loan-health u0)  ;; Check loan ID 0
```

4. **Repay Loan**:
```clarity
(contract-call? .cryptolend repay-loan u0)  ;; Repay loan ID 0
```

## Public Functions

### Lending Functions
- `provide-liquidity(amount)` - Deposit tokens to earn interest
- `withdraw-liquidity(amount)` - Withdraw deposited tokens  
- `claim-interest()` - Claim earned interest rewards

### Borrowing Functions
- `deposit-collateral(amount, collateral-type)` - Add collateral to account
- `request-loan(loan-amount, collateral-type)` - Borrow against collateral
- `repay-loan(loan-id)` - Repay loan with interest
- `extend-loan(loan-id, additional-blocks)` - Extend loan term

### Liquidation Functions
- `liquidate-loan(loan-id)` - Liquidate undercollateralized loan

### Administrative Functions
- `pause-protocol(paused)` - Emergency protocol control (admin only)

## Query Functions

### Loan Information
- `get-loan-details(loan-id)` - Complete loan information
- `get-loan-health(loan-id)` - Loan health metrics
- `calculate-loan-cost(principal, blocks)` - Estimate loan costs

### User Information
- `get-borrower-collateral(borrower)` - User's available collateral
- `get-lender-deposits(lender)` - User's liquidity deposits
- `get-interest-earned(lender)` - User's pending interest

### Protocol Information
- `get-protocol-stats()` - Overall protocol metrics

## Interest & Fee Structure

### Interest Calculation
- **Base Rate**: 5% annual interest
- **Calculation**: Simple interest based on loan duration
- **Distribution**: 80% to lenders, 20% to protocol reserves

### Fee Breakdown
- **Borrowing Interest**: 5% annually on principal
- **Extension Fee**: 1% of principal for term extensions  
- **Liquidation Penalty**: 10% of collateral value

### Example Loan Calculation (100,000 token loan, 30 days):
- Principal: 100,000 tokens
- Interest (30 days): ~411 tokens (5% annually)
- Total repayment: 100,411 tokens
- Required collateral: 150,000 tokens (150% ratio)

## Risk Management

### Collateralization
- **Minimum Ratio**: 150% at loan origination
- **Liquidation Threshold**: 120% ratio triggers liquidation
- **Buffer Zone**: 30% safety margin for price volatility

### Liquidation Process
1. Loan health drops below 120% collateral ratio
2. Anyone can trigger liquidation
3. Liquidator receives collateral minus 10% penalty
4. Penalty goes to protocol reserves
5. Loan marked as liquidated

### Protocol Safety
- **Over-collateralization**: Protects against collateral devaluation
- **Automated Liquidations**: Prevent accumulation of bad debt
- **Reserve Fund**: Additional backstop for extreme scenarios
- **Utilization Monitoring**: Track lending pool health

## Protocol Metrics

The protocol tracks comprehensive statistics:

### Liquidity Metrics
- Total liquidity provided by lenders
- Total amount currently borrowed
- Utilization rate (borrowed/total liquidity)
- Available liquidity for new loans

### Loan Metrics  
- Total number of loans created
- Active loan count
- Default/liquidation rates
- Average loan size and duration

### Financial Metrics
- Total interest earned
- Protocol reserve balance
- Lender yield rates
- Borrower demand metrics

## Risk Considerations

### For Lenders
- **Smart Contract Risk**: Code vulnerabilities or exploits
- **Liquidity Risk**: Inability to withdraw during high utilization
- **Interest Rate Risk**: Rates may fluctuate with market conditions

### For Borrowers
- **Liquidation Risk**: Collateral price drops may trigger liquidation
- **Interest Rate Risk**: Rates may increase during loan term
- **Extension Costs**: Additional fees for loan extensions

## Development & Testing

### Prerequisites
- Stacks blockchain development environment
- Clarity language tools
- Testing framework (Clarinet)

### Local Development
```bash
# Run comprehensive tests
clarinet test

# Check contract syntax
clarinet check

# Deploy to local devnet
clarinet deploy --network devnet
```

### Testing Coverage
- Unit tests for all public functions
- Integration tests for complete lending workflows
- Liquidation scenario testing
- Edge case validation

## Error Codes

| Code | Description |
|------|-------------|
| u400 | Unauthorized action |
| u401 | Loan not found |
| u402 | Insufficient collateral |
| u403 | Loan currently active |
| u404 | Loan has been defaulted/liquidated |
| u405 | Loan already repaid |
| u406 | Insufficient liquidity in protocol |
| u407 | Invalid amount (zero or negative) |
| u408 | Collateral ratio too low for liquidation |
| u409 | Protocol is paused |
| u410 | Loan not yet due for action |

## Roadmap

### Phase 1: Core Protocol ✅
- Basic lending and borrowing
- Collateral management
- Interest accrual
- Liquidation mechanism

### Phase 2: Enhanced Features
- Variable interest rates based on utilization
- Multiple collateral asset support
- Governance token integration
- Advanced liquidation strategies

### Phase 3: Cross-Chain Integration
- Multi-chain collateral support
- Bridge integrations
- Cross-chain liquidations

### Phase 4: Advanced DeFi Features
- Flash loans
- Yield farming integration
- Insurance protocols
- Automated market makers for liquidations

## Contributing

We welcome contributions to improve the CryptoLend Protocol:

1. Fork the repository
2. Create feature branch
3. Commit changes
4. Push to branch
5. Open Pull Request


**CryptoLend Protocol** - Democratizing access to capital through decentralized lending infrastructure.