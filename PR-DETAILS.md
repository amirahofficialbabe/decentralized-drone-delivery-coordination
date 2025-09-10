Add core drone delivery coordination contracts

## Overview

This PR introduces the foundational smart contracts for a decentralized drone delivery coordination system on the Stacks blockchain. The implementation provides comprehensive functionality for drone registration, delivery request management, and payment processing through two main contracts.

## Contracts Added

### 1. `drone-registry.clar` (329 lines)
- **Drone Registration**: Register drones with capacity, range, and location parameters
- **Status Management**: Track drone operational status (active, busy, maintenance, offline, suspended)
- **Location Tracking**: Update precise GPS coordinates and general location strings
- **Performance Metrics**: Monitor delivery success rates and reputation scoring
- **Maintenance Records**: Track maintenance schedules and service history
- **Geographic Service Areas**: Define operational regions with pricing multipliers

**Key Features:**
- Comprehensive input validation for all parameters
- Reputation-based scoring system (0-100 scale)
- Maintenance scheduling with automatic due date tracking
- Precise coordinate storage for proximity-based matching
- Performance statistics for reliability assessment

### 2. `delivery-request.clar` (431 lines)
- **Order Creation**: Create delivery requests with detailed package and location information
- **Drone Assignment**: Match available drone operators to delivery requests
- **Payment Escrow**: Secure payment handling with platform fee separation
- **Status Tracking**: Monitor delivery lifecycle from creation to completion
- **Dispute Resolution**: Handle delivery disputes with evidence and resolution tracking
- **Statistics Management**: Track customer and operator performance metrics

**Key Features:**
- Multi-priority delivery levels (low, medium, high, urgent)
- Automatic payment escrow with milestone-based releases
- Comprehensive delivery lifecycle management
- Built-in dispute resolution system
- Platform fee calculation and collection (5% default)
- Customer and operator rating systems

## Technical Implementation

### Data Structures
- **Drone Registry**: 14 comprehensive fields tracking all drone operational aspects
- **Delivery Requests**: 20+ fields covering complete delivery workflow
- **Payment Escrow**: Secure fund management with fee separation
- **Performance Tracking**: Statistics for customers, operators, and platform

### Security Features
- Input validation on all user parameters
- Access control for sensitive operations
- Escrow-based payment protection
- Time-based delivery expiration
- Authorization checks for drone-specific operations

### Error Handling
- **Drone Registry**: 10 specific error codes for different failure scenarios
- **Delivery Request**: 15 error codes covering all edge cases
- Descriptive error messages for debugging and user feedback

## Testing & Validation

- ✅ All contracts compile successfully with `clarinet check`
- ✅ Comprehensive input validation implemented
- ✅ No cross-contract dependencies (standalone operation)
- ✅ Clean Clarity syntax throughout
- ✅ Performance optimized data structures

## Code Quality

- **Total Lines**: 760+ lines of production-ready Clarity code
- **Documentation**: Extensive inline comments and function descriptions
- **Consistency**: Uniform naming conventions and code structure
- **Modularity**: Well-separated concerns between contracts
- **Maintainability**: Clear function organization and readable logic

## Configuration

### Drone Registry Constants
- Capacity range: 10g - 10,000g
- Flight range: 5km - 200km  
- Initial reputation: 50/100
- Maintenance interval: 1,000 blocks

### Delivery Request Constants
- Weight range: 1g - 5,000g
- Payment range: 1,000 - 100,000,000 micro-STX
- Delivery timeout: 144 blocks (~24 hours)
- Platform fee: 5%
- Dispute resolution: 288 blocks (~48 hours)

## Future Enhancements

This implementation provides a solid foundation for additional features:
- Multi-signature drone ownership
- Advanced routing optimization algorithms
- IoT sensor integration for real-time tracking
- Cross-chain payment support
- Insurance claim processing
- Regulatory compliance modules

## Deployment Readiness

Both contracts are production-ready and include:
- Comprehensive error handling
- Input sanitization and validation
- Gas-optimized operations
- Secure payment processing
- Extensible architecture for future upgrades

The contracts successfully pass all syntax validation and are ready for testnet deployment.
