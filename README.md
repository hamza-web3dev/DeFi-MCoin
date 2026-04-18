# Moroccan StableCoin (MCoin) 🏦

[![Solidity](https://img.shields.io/badge/Solidity-^0.8.18-blue?style=for-the-badge&logo=solidity)](https://soliditylang.org/)
[![Foundry](https://img.shields.io/badge/Built_with-Foundry-red?style=for-the-badge&logo=forge)](https://book.getfoundry.sh/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg?style=for-the-badge)](https://opensource.org/licenses/MIT)

A robust, decentralized, exogenous-collateralized, algorithmically pegged stablecoin implemented in Solidity. It maintains a 1-to-1 peg with the Moroccan Mad, strictly backed by WETH and WBTC collateral.

## 🌟 Overview

The **Moroccan StableCoin (MCoin)** smart contract system functions similarly to MakerDAO's DAI, but without governance tokens or fees. Users mint MC by depositing overcollateralized assets (WETH or WBTC) into the `MCEngine`. The system programmatically ensures that every MC issued is backed by significantly more value in collateral, maintaining the health of the stablecoin peg.

### Core Mechanisms
- **Algorithmic Peg**: Unanchored to fiat, heavily reliant on Chainlink price oracles to peg to $1.00 USD, and a second Oracle made to ensure the convertion between USD and Mad, it's a multi signature Oracle Contract, that requires approval of more than half of the owners (A bit centralized in a decentralized project, A temporary solution!).
- **Exogenous Collateral**: Accepts crypto assets (WETH/WBTC) directly, keeping the system decentralized in that matter.
- **Overcollateralized**: The total value of locked collateral always exceeds the total value of minted MC (Minimum 200% Collateralization Ratio).

## 🏗 System Architecture

The core of the project relies on three pillars:

- `MCEngine`: The brains of the protocol. Responsible for the minting, collateral depositing, redeeming, burning, and liquidations.
- `MCoin`: An ERC20 standard token with burn capabilities, completely governed by the `MCEngine`.
- `OracleLib`: A security wrapper around Chainlink price feeds that intercepts stale prices to pause operations gracefully and protect the peg.

```mermaid
graph TD;
    User[User/Traders] -->|Deposits WETH/WBTC| MCEngine;
    User -->|Mints/Burns| MCEngine;
    User -.->|Liquidates Undercollateralized Positions| MCEngine;
    MCEngine -->|Mints/Burns MC Token| MC[The Moroccan Decentralized Stablecoin];
    MCEngine -->|Fetches USD Price| OracleLib[Oracle Lib];
    OracleLib -->|Check Staleness| Chainlink[Chainlink V3 Aggregators];
```

## 🛡 Security & Testing

This repository enforces a high degree of confidence via rigorous testing.

- **Fuzz Testing / Stateful Invariants**: Fuzzers are configured to blast the system with unexpected values ensuring invariants (e.g. `Collateral Value >= MC Total Supply`) hold true under any combination of state transitions.
- **Mock Failure Paths**: Tested for ERC20 transfer failures and stablecoin mint failures using custom uncooperative mocks to prove the system effectively prevents lockups or invalid states.
- **Circuit Breakers**: `OracleLib` strictly rejects any prices older than 3 hours to safeguard against halted off-chain Chainlink feeds.

```bash
# Run over 40+ unit & mock failure tests
forge test

# Run exhaustive property-based invariant tests
forge test --mt invariant
```

## 🚀 Getting Started

### Prerequisites

- [Foundry](https://getfoundry.sh/) installed locally.

### Installation

```bash
git clone https://github.com/your-username/DEFI-STABLECOIN.git
cd DEFI-STABLECOIN
forge install
forge build
```

### Deployment

To deploy onto Anvil (local testnet):
```bash
# Terminal 1
anvil

# Terminal 2
forge script script/DeployDSC.s.sol --rpc-url http://localhost:8545 --broadcast
```

## 🤝 Contributing
Contributions, issues, and feature requests are welcome!

## 📜 License
This project is licensed under the MIT License - see the `LICENSE` file for details.

# Thank you!

If you appreciated this, feel free to follow me or donate!

ETH/zkSync/Arbitrum/Optimism Address: 0x003A0CD658ACE3F5165a04D7394f07EEF4938b43

[![Twitter](https://img.shields.io/badge/Twitter-1DA1F2?style=for-the-badge&logo=twitter&logoColor=white)](https://x.com/hamza_web3dev)
[![MANTRACH Hamza Linkedin](https://img.shields.io/badge/LinkedIn-0077B5?style=for-the-badge&logo=linkedin&logoColor=white)](https://www.linkedin.com/in/mantrach-hamza)