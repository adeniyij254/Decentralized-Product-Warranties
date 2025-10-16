# 🛡️ Decentralized Product Warranties

A blockchain-based warranty system that enables brands to issue NFT warranties with on-chain expiry, terms, and claim processing logic.

## 🌟 Features

- 🏷️ **NFT Warranties**: Each warranty is represented as a unique NFT
- 🏢 **Brand Authorization**: Only authorized brands can issue warranties
- ⏰ **Automatic Expiry**: Built-in expiration logic based on block height
- 📋 **Claim Management**: File and process warranty claims on-chain
- 🔄 **Transferable**: Warranties can be transferred between users
- 📊 **Claim Limits**: Configurable maximum claims per warranty

## 🚀 Getting Started

### Prerequisites

- Clarinet installed
- Stacks wallet for testing

### Installation

```bash
clarinet new warranty-project
cd warranty-project
```

Copy the contract code into `contracts/Decentralized-Product-Warranties.clar`

## 📖 Usage

### For Contract Owner

**Authorize a brand:**
```clarity
(contract-call? .Decentralized-Product-Warranties authorize-brand 'SP1EXAMPLE...)
```

### For Brands

**Issue a warranty:**
```clarity
(contract-call? .Decentralized-Product-Warranties issue-warranty 
  'SP1CUSTOMER... 
  "PROD-12345" 
  "Smartphone XYZ" 
  u52560 
  "Standard manufacturer warranty" 
  u3)
```

**Process a claim:**
```clarity
(contract-call? .Decentralized-Product-Warranties process-claim 
  u1 
  "approved" 
  "Replacement device shipped")
```

### For Customers

**File a warranty claim:**
```clarity
(contract-call? .Decentralized-Product-Warranties file-claim 
  u1 
  "defect" 
  "Screen flickering issue")
```

**Transfer warranty:**
```clarity
(contract-call? .Decentralized-Product-Warranties transfer-warranty 
  u1 
  'SP1NEWOWNER...)
```

## 🔍 Read-Only Functions

- `get-warranty` - Get warranty details
- `get-claim` - Get claim information
- `is-warranty-valid` - Check if warranty is still valid
- `get-warranty-expiry` - Get warranty expiration block
- `get-remaining-claims` - Get remaining claim count
- `is-brand-authorized` - Check if brand is authorized

## 🏗️ Contract Structure

### Data Maps
- `warranties` - Stores warranty information
- `warranty-claims` - Stores claim details
- `authorized-brands` - Tracks authorized brands

### NFT Token
- `warranty-nft` - Represents warranty ownership

## 🧪 Testing

Run tests with Clarinet:

```bash
clarinet test
```

## 📝 Error Codes

- `u100` - Not authorized
- `u101` - Warranty not found
- `u102` - Warranty expired
- `u103` - Warranty inactive
- `u104` - Maximum claims reached
- `u105` - Not owner
- `u106` - Claim not found
- `u107` - Invalid period
- `u108` - Brand not authorized

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📄 License

This project is licensed under the MIT License.

## 🔗 Links

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)
- [Clarity Language Reference](https://docs.stacks.co/clarity/)
```

**Git Commit Message:**
```
feat: implement decentralized NFT warranty system with claim processing
```

**GitHub Pull Request Title:**
```
🛡️ Add Decentralized Product Warranties Smart Contract
```

**GitHub Pull Request Description:**
```
## Summary
Added a comprehensive decentralized warranty system that enables brands to issue NFT-based product warranties with on-chain claim processing.

## Features Added
- ✅ NFT warranty issuance system
- ✅ Brand authorization mechanism  
- ✅ Automatic warranty expiry based on block height
- ✅ On-chain claim filing and processing
- ✅ Warranty transfer functionality
- ✅ Comprehensive read-only functions for warranty validation

## Technical Details
- Uses Clarity smart contract language
- Implements NFT standard for warranty tokens
- Block height-based expiry system
- Role-based access control for brands
- Claim limit enforcement per warranty

## Testing
- All core functions implemented and ready for testing
- Error handling for edge cases
- Read-only functions for frontend integration

Ready for review and testing! 🚀
