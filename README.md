# Clarity Parametric Insurance Platform

A decentralized parametric insurance platform built on Stacks blockchain using Clarity smart contracts. This system enables automated insurance payouts based on verifiable oracle data triggers without requiring manual claims processing.

## Overview

Parametric insurance is a type of insurance that pays out predetermined amounts based on the occurrence of specific, measurable events (parameters) rather than traditional loss assessment. This platform leverages blockchain technology to create transparent, automated, and trustless insurance products.

## Features

### Automated Policy Management
- Create custom insurance policies with flexible parameters
- Define coverage amounts, premiums, and triggering conditions
- Support for multiple insurance types (weather, flight delays, risk indices)
- Policy lifecycle management (active, triggered, expired, cancelled)

### Oracle-Driven Triggers
- Integration with external data sources through oracle mechanisms
- Weather-based triggers (temperature, rainfall, wind speed)
- Flight delay triggers with airline and flight number matching
- Custom risk index thresholds
- Secure oracle authorization system

### Instant Automated Payouts
- Automatic claim processing when trigger conditions are met
- No manual claims submission required
- Immediate fund distribution upon trigger activation
- Transparent payout history tracking

### Treasury Management
- Premium collection and pooling
- Collateral requirements for policy creation
- Fund allocation for active policies
- Administrative controls for platform sustainability

## Use Cases

### Weather Insurance
Protect against adverse weather conditions:
- Crop insurance for farmers (drought, excessive rainfall)
- Event cancellation insurance (rain on outdoor events)
- Temperature-based coverage (extreme heat/cold)

### Flight Delay Insurance
Automatic compensation for flight disruptions:
- Predefined payouts for delays exceeding thresholds
- No claim forms or proof requirements
- Instant payment upon flight status confirmation

### Custom Risk Indices
Coverage based on various risk metrics:
- Market volatility indices
- Natural disaster severity ratings
- Economic indicators
- Supply chain disruption metrics

## Technical Architecture

### Smart Contracts

#### insurance-core.clar
The main contract handling all platform operations:
- Policy creation and management
- Oracle data processing
- Automated payout execution
- Treasury and fund management
- Administrative functions

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation

```bash
# Clone the repository
git clone https://github.com/Uniqueusman982/clarity-insurance-parametric.git

# Navigate to project directory
cd clarity-insurance-parametric

# Install dependencies
npm install

# Run contract checks
clarinet check

# Run tests
npm test
```

### Testing

```bash
# Check contract syntax
clarinet check

# Run all tests
npm test

# Run Clarinet console for interactive testing
clarinet console
```

## Contract Interface

### Policy Creation
Create a new insurance policy by specifying:
- Policy type (weather, flight, risk-index)
- Coverage amount
- Premium cost
- Trigger parameters and thresholds
- Duration/expiration

### Oracle Updates
Authorized oracles submit data that automatically:
- Match against active policies
- Evaluate trigger conditions
- Execute payouts when thresholds are met

### Policy Management
- View policy details and status
- Cancel policies before expiration
- Query payout history
- Check active coverage

## Security Considerations

- Oracle authorization to prevent data manipulation
- Principal-based access controls
- Read-only functions for transparency
- Overflow protection in calculations
- Policy state validation

## Future Enhancements

- Multi-oracle consensus mechanisms
- Advanced trigger logic (compound conditions)
- Reinsurance pool mechanisms
- Policy marketplace
- Dynamic premium calculations
- Cross-chain oracle support

## License

MIT License

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## Support

For questions or issues, please open an issue on GitHub.

## Disclaimer

This is experimental software. Use at your own risk. Not audited for production use.
