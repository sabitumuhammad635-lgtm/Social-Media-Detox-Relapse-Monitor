# Social Media Detox Relapse Monitor

A blockchain-based system that documents the cyclical pattern of deleting social media apps, reinstalling them "just to check one thing," and the subsequent doom-scrolling binges that follow.

## Overview

This project leverages smart contracts to create an immutable record of social media detox attempts and inevitable relapses. By tracking these patterns on the blockchain, users can gain insights into their digital habits and perhaps find motivation to break the cycle of social media dependency.

## Features

### Core Functionality

- **Relapse Pattern Tracking**: Monitor the decreasing intervals between app deletions and shame-filled reinstalls
- **Alternative App Monitoring**: Catalog failed attempts at using "healthier" social media alternatives
- **Behavioral Analytics**: Generate insights from usage patterns and relapse data
- **Immutable Records**: Store all data on the blockchain for permanent accountability

### Smart Contracts

1. **Instagram Reinstall Velocity Calculator**
   - Measures time intervals between Instagram deletions and reinstalls
   - Tracks velocity of relapses (frequency increasing over time)
   - Provides statistical analysis of usage patterns
   - Records shame levels associated with each reinstall

2. **Twitter Replacement App Graveyard**
   - Catalogs attempts to use alternative social media platforms
   - Tracks lifespan of each "healthier" alternative (typically 2.3 days)
   - Records reasons for abandoning alternatives
   - Maintains a growing collection of failed substitutes

## Architecture

### Smart Contract Design

The system consists of two main smart contracts written in Clarity:

- **instagram-reinstall-velocity-calculator.clar**: Handles Instagram-specific tracking
- **twitter-replacement-app-graveyard.clar**: Manages alternative platform monitoring

Both contracts are designed to be:
- Gas-efficient for frequent updates
- Privacy-conscious while maintaining accountability
- Extensible for future social media platforms
- Resistant to manipulation or deletion of records

### Data Structure

```
User Profile:
├── Detox Attempts
│   ├── Platform Type
│   ├── Deletion Timestamp
│   ├── Reinstall Timestamp
│   └── Shame Index (1-10)
├── Alternative Apps
│   ├── App Name
│   ├── Install Date
│   ├── Abandon Date
│   └── Failure Reason
└── Analytics
    ├── Average Detox Duration
    ├── Relapse Velocity
    └── Pattern Recognition
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- [Node.js](https://nodejs.org/) - For running tests and development tools
- [Git](https://git-scm.com/) - Version control

### Setup

1. Clone the repository:
   ```bash
   git clone https://github.com/sabitumuhammad635-lgtm/Social-Media-Detox-Relapse-Monitor.git
   cd Social-Media-Detox-Relapse-Monitor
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
   clarinet test
   ```

## Usage

### Recording a Detox Attempt

Use the smart contract functions to log when you delete a social media app:

```clarity
(detox-attempt "instagram" block-height)
```

### Recording a Relapse

Log when you inevitably reinstall the app:

```clarity
(record-relapse "instagram" block-height shame-level)
```

### Adding Alternative Apps

Track your attempts to use healthier alternatives:

```clarity
(add-alternative-app "mastodon" "decentralized-twitter-alternative")
```

### Recording Alternative App Failure

Document when you abandon the alternative:

```clarity
(abandon-alternative "mastodon" "too-confusing-went-back-to-twitter")
```

## Development

### Project Structure

```
├── contracts/               # Smart contract source files
│   ├── instagram-reinstall-velocity-calculator.clar
│   └── twitter-replacement-app-graveyard.clar
├── tests/                  # Test files
├── settings/               # Network configuration
├── Clarinet.toml          # Project configuration
└── package.json           # Node.js dependencies
```

### Running Tests

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/instagram-reinstall-velocity-calculator_test.ts

# Check contract syntax
clarinet check
```

### Deployment

1. Configure your network settings in `settings/`
2. Deploy to testnet:
   ```bash
   clarinet publish --testnet
   ```

## Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature-name`
3. Make your changes and add tests
4. Ensure all tests pass: `clarinet test`
5. Commit your changes: `git commit -am 'Add feature'`
6. Push to the branch: `git push origin feature-name`
7. Submit a pull request

## Roadmap

- [ ] Integration with mobile app usage APIs
- [ ] Machine learning for pattern prediction
- [ ] Support for additional social media platforms
- [ ] Gamification features for successful detox attempts
- [ ] Community features for peer accountability
- [ ] Data visualization dashboard
- [ ] Integration with digital wellness tools

## Research & Psychology

This project is inspired by research on:
- Digital addiction and dopamine feedback loops
- Behavioral psychology of habit formation
- The effectiveness of self-monitoring in behavior change
- Blockchain technology for accountability systems

## Privacy & Ethics

- All data is pseudonymous and tied to wallet addresses, not personal identities
- Users maintain full control over their data
- The system encourages self-reflection rather than judgment
- No personal information is stored beyond usage patterns

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Support

If you're struggling with social media addiction, consider seeking support from:
- [Digital Wellness Institute](https://digitalwellnessinstitute.org/)
- [Center for Humane Technology](https://humanetech.com/)
- Local mental health professionals

## Acknowledgments

- The Stacks ecosystem for providing the blockchain infrastructure
- The Clarity language for smart contract development
- The countless individuals who've shared their struggles with social media addiction
- The growing community working on digital wellness solutions

---

*Remember: The goal isn't to shame yourself for relapses, but to gain awareness and gradually build healthier digital habits.*