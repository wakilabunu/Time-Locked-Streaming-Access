# 🎭 Time-Locked Streaming Access

> **NFT-powered streaming access that unlocks only during live broadcast windows**

## 🌟 Overview

Time-Locked Streaming Access is a Clarity smart contract that creates NFTs granting time-restricted access to streaming content. Each NFT acts as a digital ticket that only provides access during specific block height windows, ensuring viewers can only join streams during live broadcast times.

## ✨ Features

- **🎫 NFT-based Access Control**: Each stream access is represented by a unique NFT
- **⏰ Time-locked Access**: NFTs only grant access during predefined block height windows
- **🔒 Live-only Viewing**: Prevents access outside of scheduled broadcast times
- **👥 Batch Minting**: Create multiple access tokens for the same stream
- **📊 Real-time Validation**: Check access permissions and stream status
- **🔧 Stream Management**: Extend stream durations and manage schedules

## 🚀 Quick Start

### Deploy Contract
```bash
clarinet deploy --testnet
```

### Mint Stream Access NFT
```clarity
(contract-call? .Time-Locked-Streaming-Access create-stream-access 
    "live-concert-2024" 
    u1000     ;; start block
    u2000     ;; end block  
    'SP1234... ;; recipient
    "VIP Concert Access"
    "Access to exclusive live concert stream"
    "https://example.com/concert-image.png"
)
```

### Validate Access
```clarity
(contract-call? .Time-Locked-Streaming-Access validate-stream-access u1)
```

## 📋 Core Functions

### 🎭 **create-stream-access**
Creates a new time-locked streaming access NFT
- `stream-id`: Unique identifier for the stream
- `start-block`: Block height when access begins
- `end-block`: Block height when access expires
- `recipient`: Address to receive the NFT
- `name`: Display name for the NFT
- `description`: Description of the access
- `image`: Image URL for the NFT

### ✅ **validate-stream-access**
Validates if an NFT grants current access to a stream
- Returns success only if NFT exists and current block is within time window

### 🔄 **transfer**
Transfers NFT ownership between addresses

### 📈 **extend-stream-duration**
Extends the end block for a stream (creator only)

### 🎯 **batch-create-access**
Creates multiple NFTs for the same stream schedule

## 📊 Read Functions

### 🔍 **is-stream-active**
Check if a stream is currently live based on block height

### 👤 **can-access-stream**
Verify if a specific user can access a stream right now

### ⏱️ **blocks-until-stream-start/end**
Get countdown until stream starts or ends

### 📄 **get-stream-schedule**
Retrieve complete schedule information for a token

## 🎯 Use Cases

- **🎵 Live Concerts**: Sell access to exclusive live music streams
- **🎓 Webinars**: Time-restricted access to educational content
- **🏆 Sports Events**: Live-only viewing of sporting competitions  
- **🎬 Movie Premieres**: Exclusive first-viewing experiences
- **🎮 Gaming Tournaments**: Access to live esports streams

## 🔒 Security Features

- **Contract Owner Controls**: Only owner can create initial streams
- **NFT Ownership Validation**: Access tied to NFT ownership
- **Time Window Enforcement**: Automatic access expiration
- **Creator Permissions**: Stream creators can extend durations

## 🛠️ Development

### Test Contract
```bash
clarinet test
```

### Check Contract
```bash
clarinet check
```

### Console Testing
```bash
clarinet console
```

## 📈 Block Height Management

The contract uses Stacks block heights for timing:
- **Current Block**: `stacks-block-height`
- **Average Block Time**: ~10 minutes on Stacks mainnet
- **Planning**: Calculate blocks needed for your stream duration

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Test your changes with `clarinet test`
4. Submit a pull request

## 📄 License

MIT License - see LICENSE file for details

---

*Built with ❤️ for the Stacks ecosystem*
