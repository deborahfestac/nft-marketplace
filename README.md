# NFT Marketplace

A comprehensive NFT marketplace built on Stacks that enables creators to mint, list, and sell digital assets. Features royalty management, auction mechanisms, collection curation, and integration with external metadata storage for rich media content.

## 🌟 Features

- **NFT Minting**: Create unique digital assets with rich metadata and IPFS integration
- **Marketplace Trading**: Fixed-price sales and dynamic auction mechanisms
- **Royalty Management**: Automatic royalty payments to original creators
- **Collection Curation**: Organized collections with featured artwork
- **Auction System**: Time-based auctions with automatic settlement
- **Creator Tools**: Comprehensive dashboard for artists and creators
- **Metadata Storage**: IPFS integration for decentralized content storage
- **Revenue Sharing**: Transparent fee distribution and marketplace economics

## 🏗️ Architecture

The system consists of two main smart contracts:

### Asset Minter Contract (`asset-minter.clar`)
- Handles NFT minting with metadata validation and IPFS integration
- Manages creator royalty settings and beneficiary distributions
- Enforces collection limits and minting permissions
- Maintains asset provenance and ownership records
- Provides comprehensive minting analytics and reporting
- Supports batch minting and collection management

### Marketplace Exchange Contract (`marketplace-exchange.clar`)
- Facilitates NFT trading through fixed-price sales and auction mechanisms
- Processes royalty payments to creators automatically
- Manages escrow for secure transactions and dispute resolution
- Handles marketplace fees and revenue sharing
- Provides trading analytics and market insights
- Supports offer and bidding systems

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0+
- [Node.js](https://nodejs.org/) v16+
- [Git](https://git-scm.com/)

### Installation

1. Clone the repository:
```bash
git clone https://github.com/deborahfestac/nft-marketplace.git
cd nft-marketplace
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
npm test
```

### Local Development

Start a local development environment:

```bash
clarinet console
```

Deploy contracts to devnet:
```bash
clarinet deployments apply --devnet
```

## 📋 Smart Contract Functions

### Asset Minter

#### Public Functions
- `mint-nft(token-uri, metadata-hash, recipient, royalty-percentage)` - Mint new NFTs
- `create-collection(name, description, max-supply, royalty-rate)` - Create NFT collections
- `batch-mint(collection-id, recipients, token-uris)` - Mint multiple NFTs at once
- `set-royalty-info(token-id, recipient, percentage)` - Configure royalty payments
- `update-metadata(token-id, new-uri, new-hash)` - Update NFT metadata

#### Read-Only Functions
- `get-token-info(token-id)` - Retrieve NFT details and metadata
- `get-collection-info(collection-id)` - Get collection statistics and settings
- `get-royalty-info(token-id)` - Check royalty configuration
- `verify-metadata-integrity(token-id)` - Validate metadata authenticity

### Marketplace Exchange

#### Public Functions
- `list-for-sale(token-id, price, expiry)` - List NFT for fixed-price sale
- `create-auction(token-id, starting-price, duration, reserve-price)` - Start auction
- `place-bid(auction-id, bid-amount)` - Bid on auction items
- `buy-now(listing-id, payment-amount)` - Purchase listed NFTs
- `settle-auction(auction-id)` - Complete auction and transfer assets

#### Read-Only Functions
- `get-listing-info(listing-id)` - View sale listing details
- `get-auction-info(auction-id)` - Check auction status and bids
- `get-market-stats()` - Access marketplace analytics
- `calculate-total-cost(token-id, quantity)` - Estimate purchase costs

## 🎨 Use Cases

### Digital Art
- **Fine Art**: Original digital artwork and generative art pieces
- **Photography**: Professional photography and digital exhibitions
- **Illustrations**: Character art, concept designs, and digital paintings
- **3D Art**: Sculptures, architectural visualizations, and virtual objects

### Collectibles
- **Trading Cards**: Digital trading card games and collectible series
- **Sports Memorabilia**: Athlete cards, game highlights, and exclusive content
- **Gaming Assets**: In-game items, character skins, and virtual weapons
- **Virtual Fashion**: Wearable items for avatars and virtual worlds

### Content Creation
- **Music & Audio**: Albums, singles, exclusive tracks, and audio experiences
- **Video Content**: Short films, documentaries, and exclusive video clips
- **Literature**: Digital books, poetry collections, and exclusive manuscripts
- **Educational Content**: Courses, tutorials, and certification programs

### Utility NFTs
- **Access Passes**: VIP memberships, event tickets, and exclusive access
- **Domain Names**: Blockchain domain names and digital identity
- **Certificates**: Achievements, qualifications, and proof of authenticity
- **Governance Tokens**: DAO membership and voting rights

## 🔒 Security Features

- **Multi-signature Controls**: Critical operations require multiple approvals
- **Royalty Enforcement**: Immutable royalty payments for creators
- **Escrow Protection**: Secure fund holding during transactions
- **Metadata Integrity**: Cryptographic verification of content authenticity
- **Access Control**: Role-based permissions for different user types
- **Audit Trail**: Complete transaction history and provenance tracking

## 💰 Economic Model

### For Creators
- **Primary Sales**: 95% of initial sale proceeds (5% marketplace fee)
- **Royalty Payments**: 2.5-10% on all secondary sales
- **Collection Tools**: Free collection creation and batch minting
- **Promotional Support**: Featured collections and artist spotlights

### For Collectors
- **Transparent Pricing**: Clear fee structure and cost breakdowns
- **Authenticity Guarantee**: Verified provenance and creator attribution
- **Resale Rights**: Full ownership transfer and trading capabilities
- **Market Analytics**: Price history and market trend insights

### For the Platform
- **Transaction Fees**: 5% on primary sales, 2.5% on secondary sales
- **Premium Features**: Enhanced analytics, promotion, and curation services
- **Staking Rewards**: Platform token staking for reduced fees
- **Governance Participation**: Community-driven platform development

## 🧪 Testing

Run the comprehensive test suite:

```bash
# Run all tests
npm test

# Run specific test files
npm test -- asset-minter.test.ts
npm test -- marketplace-exchange.test.ts

# Run tests with coverage
npm run test:coverage
```

## 🌐 Deployment

### Testnet Deployment

1. Update your deployment configuration in `settings/Testnet.toml`
2. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Update your deployment configuration in `settings/Mainnet.toml`
2. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

## 📖 Usage Examples

### Minting an NFT

```clarity
(contract-call? .asset-minter mint-nft 
  u"ipfs://QmYourTokenURI" 
  0x1234567890abcdef 
  'SP1COLLECTOR... 
  u500) ;; 5% royalty
```

### Listing for Sale

```clarity
(contract-call? .marketplace-exchange list-for-sale 
  u1 ;; token-id
  u1000000000 ;; price in microSTX
  (+ block-height u1440)) ;; expiry in ~10 days
```

### Creating an Auction

```clarity
(contract-call? .marketplace-exchange create-auction 
  u2 ;; token-id
  u500000000 ;; starting price
  u1440 ;; duration in blocks
  u800000000) ;; reserve price
```

### Placing a Bid

```clarity
(contract-call? .marketplace-exchange place-bid 
  u1 ;; auction-id
  u1200000000) ;; bid amount
```

## 🤝 Contributing

We welcome contributions! Please see our [Contributing Guidelines](CONTRIBUTING.md) for details.

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- Built with [Clarity](https://clarity-lang.org/) smart contract language
- Powered by [Stacks](https://stacks.co/) blockchain
- Development tooling by [Clarinet](https://github.com/hirosystems/clarinet)

## 📞 Support

- GitHub Issues: [Create an issue](https://github.com/deborahfestac/nft-marketplace/issues)
- Documentation: [Clarity Language Reference](https://docs.stacks.co/clarity)
- Community: [Stacks Discord](https://discord.gg/stacks)

---

**⚠️ Security Notice**: This project is for educational and development purposes. Always conduct thorough security audits before deploying to mainnet with real value.