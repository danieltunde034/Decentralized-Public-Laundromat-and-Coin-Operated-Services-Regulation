# Decentralized Public Laundromat and Coin-Operated Services Regulation

A comprehensive blockchain-based system for regulating and managing public laundromats and coin-operated services using Clarity smart contracts on the Stacks blockchain.

## System Overview

This system provides decentralized regulation and oversight for:
- Self-service laundry facilities
- Coin-operated machines (arcade games, car washes, etc.)
- Water usage monitoring and conservation
- Equipment safety inspections
- Customer dispute resolution

## Smart Contracts

### 1. Laundromat Licensing Contract (`laundromat-licensing.clar`)
- Issues permits for self-service laundry facilities
- Tracks compliance with health codes
- Manages license renewals and revocations
- Maintains facility registration database

### 2. Coin-Operated Machine Oversight Contract (`coin-machine-oversight.clar`)
- Regulates arcade games, car washes, and other coin-operated businesses
- Tracks machine registrations and compliance
- Manages operational permits
- Monitors revenue reporting

### 3. Water Usage Monitoring Contract (`water-usage-monitoring.clar`)
- Tracks water consumption in commercial laundries
- Implements conservation incentives
- Manages billing and usage reports
- Enforces water usage limits

### 4. Equipment Safety Inspection Contract (`equipment-safety-inspection.clar`)
- Ensures washing machines and dryers meet safety standards
- Tracks electrical and fire safety compliance
- Manages inspection schedules and certificates
- Handles safety violation reporting

### 5. Customer Dispute Resolution Contract (`customer-dispute-resolution.clar`)
- Handles complaints about machine malfunctions
- Processes refund requests
- Manages dispute arbitration
- Tracks resolution outcomes

## Key Features

- **Decentralized Governance**: No single point of control
- **Transparent Operations**: All transactions and decisions recorded on blockchain
- **Automated Compliance**: Smart contract enforcement of regulations
- **Dispute Resolution**: Fair and transparent complaint handling
- **Resource Conservation**: Water usage tracking and incentives
- **Safety Assurance**: Mandatory equipment inspections

## Data Structures

### Facility Registration
- Facility ID
- Owner information
- Location details
- License status
- Compliance history

### Machine Registration
- Machine ID
- Type and specifications
- Safety certifications
- Operational status
- Revenue tracking

### Water Usage Records
- Facility ID
- Usage periods
- Consumption amounts
- Conservation metrics
- Billing information

### Safety Inspections
- Equipment ID
- Inspection dates
- Safety ratings
- Violation records
- Certificate status

### Dispute Cases
- Case ID
- Customer information
- Complaint details
- Resolution status
- Refund amounts

## Getting Started

1. Install dependencies:
   \`\`\`bash
   npm install
   \`\`\`

2. Run tests:
   \`\`\`bash
   npm test
   \`\`\`

3. Deploy contracts:
   \`\`\`bash
   clarinet deploy
   \`\`\`

## Testing

The system includes comprehensive tests using Vitest to ensure:
- Contract functionality
- Data integrity
- Access control
- Error handling
- Edge cases

## Compliance Standards

- Health department regulations
- Electrical safety codes
- Fire safety requirements
- Water conservation mandates
- Consumer protection laws

## License

MIT License - See LICENSE file for details
