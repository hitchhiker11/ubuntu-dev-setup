# Ubuntu Dev Setup - Example Configuration
#
# This file demonstrates how you might customize the installation.
# The main script doesn't read this file directly, but it shows
# the components available for selective installation.

# Example 1: Install only essential development tools
# ./script.sh vps --only system_utils,nodejs,python

# Example 2: Install only databases
# ./script.sh vps --only databases

# Example 3: Install web development stack
# ./script.sh vps --only nodejs,frontend,backend,docker

# Available components:
# - system_utils: htop, bat, fzf, git, etc.
# - security: ufw, fail2ban (VPS only)
# - nodejs: Node.js via NVM, npm, yarn, pnpm
# - python: Python 3, pip, virtualenv tools
# - docker: Docker and Docker Compose
# - databases: PostgreSQL, MySQL, Redis, MongoDB
# - frontend: React, Vue, Angular CLIs, create tools
# - backend: FastAPI, Flask, Django
# - git: Git configuration
# - shell: Bash aliases and shell customization

# Example: Install only core development tools without databases
# ./script.sh vps --only system_utils,nodejs,python,frontend,backend

# Example: Install only infrastructure tools
# ./script.sh vps --only docker,databases,security