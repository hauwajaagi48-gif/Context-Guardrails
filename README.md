# Context-Guardrails

> Keeps you in the right work context

## Overview

Context-Guardrails is a smart contract system built on the Stacks blockchain using Clarity. It helps developers and users maintain focus on their primary tasks by detecting context switching and providing gentle reminders to return to their main work.

## Problem Statement

In modern development environments, it's easy to lose focus by switching between multiple projects, tabs, and contexts. This constant context-switching reduces productivity and increases cognitive load. Context-Guardrails addresses this by:

- **Detecting cross-project tab hopping** through window scope monitoring
- **Providing gentle anchors** back to primary tasks with contextual summaries
- **Maintaining work boundaries** without being intrusive

## Architecture

The system consists of two main smart contracts:

### 1. window-scope-watch
Monitors and tracks window/tab activity to detect when users switch between different project contexts. This contract:
- Records window scope transitions
- Identifies patterns of context switching
- Maintains a history of active contexts
- Triggers alerts when excessive context switching is detected

### 2. gentle-reanchor
Provides non-intrusive reminders and summaries to help users return to their primary task. This contract:
- Stores task anchors and descriptions
- Generates contextual summaries
- Delivers gentle notifications
- Tracks re-anchoring success rates

## Features

- **Privacy-First**: All data is stored on-chain with user control
- **Customizable Thresholds**: Set your own sensitivity for context-switch detection
- **Non-Intrusive**: Gentle reminders that don't disrupt flow state
- **Transparent**: Open-source Clarity smart contracts
- **Decentralized**: Runs entirely on the Stacks blockchain

## Smart Contract Details

Both contracts are written in Clarity and follow best practices:
- No cross-contract dependencies
- Simple, readable code structure
- Comprehensive error handling
- Efficient data structures using Clarity maps and lists

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for interaction
- Basic understanding of Clarity and smart contracts

### Installation

```bash
# Clone the repository
git clone https://github.com/hauwajaagi48-gif/Context-Guardrails.git

# Navigate to project directory
cd Context-Guardrails

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Usage

1. Deploy the contracts to the Stacks blockchain
2. Configure your window scope monitoring preferences
3. Set your primary task anchor
4. Let the system monitor and guide your focus

## Development

```bash
# Create a new contract
clarinet contract new <contract-name>

# Run the console
clarinet console

# Check syntax
clarinet check
```

## Testing

Tests are written using Vitest and can be found in the `tests/` directory.

```bash
npm test
```

## Configuration

Contract parameters can be configured in `Clarinet.toml`:
- Network settings (Devnet, Testnet, Mainnet)
- Contract deployment addresses
- Cost estimates

## Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request

## License

MIT License - see LICENSE file for details

## Support

For issues, questions, or contributions, please open an issue on GitHub.

## Roadmap

- [ ] Add browser extension integration
- [ ] Implement mobile notifications
- [ ] Add analytics dashboard
- [ ] Support for team coordination
- [ ] Integration with popular IDEs

---

Built with ❤️ using Clarity on Stacks
