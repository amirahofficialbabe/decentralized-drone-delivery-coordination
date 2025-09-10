# Decentralized Drone Delivery Coordination

A blockchain-based system for coordinating autonomous drone delivery services using smart contracts on the Stacks blockchain.

## Overview

This project implements a decentralized system for drone delivery coordination, enabling autonomous drones to register, accept delivery requests, and execute deliveries in a trustless environment. The system consists of two primary smart contracts that work together to manage the entire delivery ecosystem.

## Smart Contracts

### 1. Drone Registry Contract
The drone registry contract manages the registration and status tracking of delivery drones in the network.

**Key Features:**
- Drone registration with capacity and operational parameters
- Real-time status tracking (active, busy, maintenance, offline)
- Location-based drone discovery
- Performance metrics and reputation scoring
- Owner verification and access controls

### 2. Delivery Request Contract
The delivery request contract handles the creation, matching, and execution of delivery orders.

**Key Features:**
- Delivery request creation with pickup/destination coordinates
- Automatic drone matching based on proximity and availability
- Escrow payment system with milestone-based releases
- Delivery confirmation and dispute resolution
- Performance tracking and customer ratings

## System Architecture

```
┌─────────────────┐    ┌──────────────────────┐
│   Drone Owner   │    │     Customer         │
└─────────┬───────┘    └──────────┬───────────┘
          │                       │
          ▼                       ▼
┌─────────────────┐    ┌──────────────────────┐
│ Drone Registry  │◄──►│ Delivery Request     │
│   Contract      │    │    Contract          │
└─────────────────┘    └──────────────────────┘
```

## Getting Started

### Prerequisites

- [Clarinet](https://docs.hiro.so/clarinet) - Smart contract development framework
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Git](https://git-scm.com/)

### Installation

1. Clone the repository:
```bash
git clone https://github.com/amirahofficialbabe/decentralized-drone-delivery-coordination.git
cd decentralized-drone-delivery-coordination
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

### Running Tests

Execute the test suite to verify contract functionality:

```bash
clarinet test
```

Run specific test files:
```bash
clarinet test tests/drone-registry_test.ts
clarinet test tests/delivery-request_test.ts
```

### Local Development

Start a local development environment:

```bash
clarinet console
```

This opens an interactive console where you can deploy and test contracts.

### Deployment

Deploy to testnet:
```bash
clarinet publish --testnet
```

Deploy to mainnet:
```bash
clarinet publish --mainnet
```

## Usage Examples

### Registering a Drone

```clarity
(contract-call? .drone-registry register-drone 
  u100          ;; capacity in grams
  u50           ;; max flight distance in km
  "GPS-001"     ;; GPS coordinates
)
```

### Creating a Delivery Request

```clarity
(contract-call? .delivery-request create-delivery
  "PICKUP-GPS"   ;; pickup location
  "DEST-GPS"     ;; destination location
  u50           ;; package weight
  u100000       ;; payment amount in STX
)
```

### Accepting a Delivery

```clarity
(contract-call? .delivery-request accept-delivery
  u1            ;; delivery ID
)
```

## Contract API Reference

### Drone Registry Contract

#### Public Functions
- `register-drone(capacity, range, location)` - Register a new drone
- `update-drone-status(status)` - Update drone operational status
- `update-location(new-location)` - Update current drone position
- `get-available-drones(location, radius)` - Find nearby available drones

#### Read-Only Functions
- `get-drone-info(drone-id)` - Get drone details
- `get-drone-status(drone-id)` - Get current drone status
- `is-drone-registered(principal)` - Check if address owns a registered drone

### Delivery Request Contract

#### Public Functions
- `create-delivery(pickup, destination, weight, payment)` - Create new delivery request
- `accept-delivery(delivery-id)` - Accept delivery as drone operator
- `confirm-pickup()` - Confirm package pickup
- `confirm-delivery()` - Confirm package delivery
- `dispute-delivery(reason)` - Raise delivery dispute

#### Read-Only Functions
- `get-delivery-info(delivery-id)` - Get delivery details
- `get-delivery-status(delivery-id)` - Get current delivery status
- `get-user-deliveries(user)` - Get user's delivery history

## Data Models

### Drone Registration
```clarity
{
  owner: principal,
  capacity: uint,
  max-range: uint,
  current-location: (string-ascii 50),
  status: (string-ascii 20),
  total-deliveries: uint,
  success-rate: uint,
  registration-block: uint
}
```

### Delivery Request
```clarity
{
  customer: principal,
  drone-operator: (optional principal),
  pickup-location: (string-ascii 50),
  destination: (string-ascii 50),
  package-weight: uint,
  payment-amount: uint,
  status: (string-ascii 20),
  created-block: uint,
  completion-block: (optional uint)
}
```

## Security Considerations

- All financial transactions use escrow mechanisms
- Access controls prevent unauthorized contract modifications
- Input validation on all user-provided data
- Reputation system discourages malicious behavior
- Time-based delivery confirmations prevent indefinite locks

## Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/new-feature`
3. Make your changes and test thoroughly
4. Commit your changes: `git commit -am 'Add new feature'`
5. Push to the branch: `git push origin feature/new-feature`
6. Submit a pull request

### Development Guidelines

- Follow Clarity coding standards
- Include comprehensive test coverage
- Document all public functions
- Use descriptive variable names
- Add inline comments for complex logic

## Testing

The project includes comprehensive test coverage for all contract functions:

- Unit tests for individual contract functions
- Integration tests for cross-contract interactions
- Edge case testing for error conditions
- Gas optimization testing

Run the full test suite:
```bash
npm test
```

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Support

For support and questions:
- Open an issue on GitHub
- Join our Discord community
- Check the documentation wiki

## Roadmap

- [ ] Multi-signature drone ownership
- [ ] Advanced routing optimization
- [ ] Integration with IoT sensors
- [ ] Mobile app for customers
- [ ] Real-time tracking dashboard
- [ ] Insurance integration
- [ ] Cross-chain compatibility

## Acknowledgments

- Stacks Foundation for blockchain infrastructure
- Clarinet team for development tools
- Community contributors and testers
