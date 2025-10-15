# Ubuntu Dev Starter 🚀

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Ubuntu 20.04+](https://img.shields.io/badge/Ubuntu-20.04+-important)](https://ubuntu.com/)
[![Bash](https://img.shields.io/badge/Bash-5.0+-green)](https://www.gnu.org/software/bash/)

One-command setup for fullstack development environment on Ubuntu (WSL/VPS).

## Quick Start

```bash
# For VPS
wget -qO- https://raw.githubusercontent.com/hitchhiker11/ubuntu-dev-setup/main/script.sh | sudo bash -s -- vps

# For WSL  
wget -qO- https://raw.githubusercontent.com/hitchhiker11/ubuntu-dev-setup/main/script.sh | sudo bash -s -- wsl
```

## What's Included

- ✅ **Node.js** (via NVM) + npm/yarn/pnpm
- ✅ **Python** + pip/pipenv/poetry  
- ✅ **Databases**: PostgreSQL, MySQL, Redis, MongoDB
- ✅ **Docker** & Docker Compose
- ✅ **Frontend**: React, Svelte, Astro, Vue
- ✅ **Backend**: FastAPI, Flask, Django, Express
- ✅ **Tools**: Git, htop, ripgrep, bat, fzf

## Advanced Usage

```bash
# Dry run (see what will be installed)
./script.sh vps --dry-run

# Selective installation
./script.sh vps --only docker,nodejs,python

# Dry run with selective installation
./script.sh vps --dry-run --only docker,nodejs
```

## Supported Environments

- Ubuntu 20.04 LTS
- Ubuntu 22.04 LTS  
- Ubuntu 24.04 LTS
- WSL2 (Windows Subsystem for Linux)
- VPS/Cloud instances

## Components

### System Utilities
- htop, net-tools, dnsutils, tcpdump
- tree, ripgrep, bat, fzf
- nethogs, iotop, jq
- vim, nano, git, git-lfs

### Development Tools
- Node.js (latest LTS and current via NVM)
- Python 3 with pip, venv, development headers
- Docker & Docker Compose
- Package managers: npm, yarn, pnpm

### Frameworks & Libraries
- Frontend: create-react-app, create-next-app, create-vite, Vue CLI, Angular CLI
- Backend: FastAPI, Flask, Django, Express.js
- TypeScript, ts-node, nodemon, pm2

### Databases
- PostgreSQL with contrib
- MySQL server and client
- Redis server
- MongoDB (VPS only)

### Security (VPS only)
- UFW (Uncomplicated Firewall)
- Fail2ban with SSH protection

### Shell Environment
- Git aliases and global .gitignore
- Bash aliases for development
- Docker aliases for easier container management

## Requirements

- Ubuntu 20.04/22.04/24.04
- At least 2GB RAM (4GB+ recommended)
- At least 10GB free disk space (20GB+ recommended)
- Internet connection

## Safety Features

- Detailed logging to timestamped files
- Dry-run mode to preview installations
- Selective installation for specific components
- Error handling with informative messages
- System resource checks

## Customization

For custom configurations, you can run the script with selective installation flag:

```bash
# Install only essential tools
./script.sh vps --only system_utils,python,docker

# Install only frontend development tools
./script.sh vps --only nodejs,frontend
```

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Author

Created by [Your Name Here]

## Support

If you encounter any issues or have questions, please [open an issue](https://github.com/hitchhiker11/ubuntu-dev-setup/issues) in this repository.