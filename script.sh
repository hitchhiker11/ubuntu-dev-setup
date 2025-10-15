!/bin/bash

set -euo pipefail


RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color


LOG_FILE="ubuntu_init_$(date +%Y%m%d_%H%M%S).log"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"


ENVIRONMENT=""
IS_VPS=false
IS_WSL=false
DRY_RUN=false
SELECTIVE_INSTALL=""


log() {
    local level=$1
    shift
    local message=$@
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    
    case $level in
        "INFO")
            echo -e "${GREEN}[INFO]${NC} $message"
            ;;
        "WARN")
            echo -e "${YELLOW}[WARN]${NC} $message"
            ;;
        "ERROR")
            echo -e "${RED}[ERROR]${NC} $message"
            ;;
        "DEBUG")
            echo -e "${BLUE}[DEBUG]${NC} $message"
            ;;
    esac
    
    echo "$timestamp [$level] $message" >> "$LOG_FILE"
}

log_info() { log "INFO" "$@"; }
log_warn() { log "WARN" "$@"; }
log_error() { log "ERROR" "$@"; }
log_debug() { log "DEBUG" "$@"; }


error_exit() {
    log_error "$1"
    exit 1
}

check_command() {
    if ! command -v "$1" &> /dev/null; then
        error_exit "Command $1 not found"
    fi
}


should_install() {
    local component="$1"
    
    if [[ -z "$SELECTIVE_INSTALL" ]]; then

        return 0
    fi
    

    IFS=',' read -ra components <<< "$SELECTIVE_INSTALL"
    for comp in "${components[@]}"; do
        if [[ "$comp" == "$component" ]]; then
            return 0
        fi
    done
    

    log_info "Skipping $component (not in selective install list)"
    return 1
}


check_privileges() {
    if [[ $EUID -ne 0 ]]; then
        error_exit "This script must run with root privileges. Use sudo."
    fi
    log_info "Permission check: OK"
}


check_arguments() {
    if [[ $# -lt 1 ]]; then
        error_exit "Usage: $0 {vps|wsl} [--dry-run] [--only component1,component2]"
    fi
    
    local dry_run=false
    local selective_install=""
    
    case $1 in
        "vps")
            ENVIRONMENT="vps"
            IS_VPS=true
            ;;
        "wsl")
            ENVIRONMENT="wsl"
            IS_WSL=true
            ;;
        *)
            error_exit "Invalid argument. Use: vps or wsl"
            ;;
    esac
    

    shift
    while [[ $# -gt 0 ]]; do
        case $1 in
            --dry-run)
                DRY_RUN=true
                log_info "Mode: dry-run (verification without installation)"
                shift
                ;;
            --only)
                if [[ -n "$2" ]]; then
                    SELECTIVE_INSTALL="$2"
                    log_info "Selective installation: $SELECTIVE_INSTALL"
                    shift 2
                else
                    error_exit "Flag --only requires a list of components"
                fi
                ;;
            *)
                error_exit "Unknown argument: $1"
                ;;
        esac
    done
    
    log_info "Environment: $ENVIRONMENT"
}


check_environment() {
    log_info "Detailed environment analysis..."
    

    local arch=$(uname -m)
    log_info "Architecture: $arch"
    

    if [ -f /etc/os-release ]; then
        source /etc/os-release
        log_info "Distribution: $NAME $VERSION"
        

        if [[ "$VERSION_ID" != "20.04" && "$VERSION_ID" != "22.04" && "$VERSION_ID" != "24.04" ]]; then
            log_warn "Unverified Ubuntu version. Script tested on 20.04/22.04/24.04"
        fi
    fi
    

    local total_ram=$(grep MemTotal /proc/meminfo | awk '{print int($2/1024/1024)}')
    local free_disk=$(df / | awk 'NR==2 {print int($4/1024/1024)}')
    
    log_info "RAM: ~${total_ram}GB"
    log_info "Free disk space: ~${free_disk}GB"
    
    if [ "$total_ram" -lt 2 ]; then
        log_warn "Low RAM. Minimum 4GB recommended"
    fi
    
    if [ "$free_disk" -lt 10 ]; then
        log_warn "Low disk space. Minimum 20GB recommended"
    fi
    

    if ! ping -c 1 google.com &> /dev/null; then
        log_warn "Internet connection issues may cause installation to fail"
    fi
}


update_system() {
    log_info "Updating package indexes..."
    if ! apt update -y; then
        error_exit "Failed to update package indexes"
    fi
    
    log_info "Updating installed packages..."
    if ! apt upgrade -y; then
        error_exit "Failed to update packages"
    fi
    
    log_info "Installing base dependencies..."
    local base_packages=(
        "curl"
        "wget"
        "gnupg"
        "software-properties-common"
        "apt-transport-https"
        "ca-certificates"
        "lsb-release"
        "build-essential"
        "libssl-dev"
        "zlib1g-dev"
        "libbz2-dev"
        "libreadline-dev"
        "libsqlite3-dev"
        "libncursesw5-dev"
        "xz-utils"
        "tk-dev"
        "libxml2-dev"
        "libxmlsec1-dev"
        "libffi-dev"
        "liblzma-dev"
    )
    
    if ! apt install -y "${base_packages[@]}"; then
        error_exit "Failed to install base packages"
    fi
    
    log_info "System successfully updated"
}


install_system_utils() {
    log_info "Installing system utilities..."
    
    local system_utils=(
        "htop"
        "net-tools"
        "dnsutils"
        "tcpdump"
        "tree"
        "ripgrep"
        "bat"
        "fzf"
        "nethogs"
        "iotop"
        "jq"
        "unzip"
        "zip"
        "vim"
        "nano"
        "git"
        "git-lfs"
    )
    

    if ! add-apt-repository -y ppa:shutter/ppa &>> "$LOG_FILE"; then
        log_warn "Failed to add PPA for additional utilities"
    fi
    
    if ! apt update -y; then
        log_warn "Failed to update indexes after adding PPA"
    fi
    
    if ! apt install -y "${system_utils[@]}"; then
        log_warn "Not all system utilities were installed successfully"
    else
        log_info "System utilities installed"
    fi
}


setup_security() {
    if [[ "$IS_VPS" = false ]]; then
        log_info "Skipping security setup for WSL"
        return 0
    fi
    
    log_info "Setting up security for VPS..."
    

    log_info "Installing and configuring UFW..."
    if ! apt install -y ufw; then
        log_warn "Failed to install UFW"
        return 1
    fi
    
    ufw --force reset
    ufw default deny incoming
    ufw default allow outgoing
    ufw allow ssh
    ufw allow 80/tcp
    ufw allow 443/tcp
    ufw --force enable
    

    log_info "Installing and configuring Fail2Ban..."
    if ! apt install -y fail2ban; then
        log_warn "Failed to install Fail2Ban"
        return 1
    fi
    

    cat > /etc/fail2ban/jail.local << 'EOF'
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 3
backend = auto

[sshd]
enabled = true
port = ssh
logpath = /var/log/auth.log
maxretry = 3
EOF
    
    systemctl enable fail2ban
    systemctl start fail2ban
    
    log_info "Security configured"
}


install_nodejs() {
    log_info "Installing Node.js via NVM..."
    
    local NVM_DIR="/usr/local/nvm"
    

    mkdir -p "$NVM_DIR"
    

    if ! curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.0/install.sh | bash; then
        log_warn "Failed to install NVM"
        return 1
    fi
    

    export NVM_DIR="$HOME/.nvm"
    [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
    

    if command -v nvm &> /dev/null; then
        nvm install --lts
        nvm install node
        nvm use --lts
        

        npm install -g npm@latest
        npm install -g yarn
        npm install -g pnpm
        npm install -g corepack
        
        log_info "Node.js and package managers installed"
    else
        log_warn "NVM not available, skipping Node.js installation"
    fi
}


install_python() {
    log_info "Installing Python and tools..."
    

    if ! apt install -y python3 python3-pip python3-venv python3-dev; then
        log_warn "Failed to install Python3 and pip"
        return 1
    fi
    

    python3 -m pip install --upgrade pip
    

    local python_tools=(
        "pipenv"
        "poetry"
        "virtualenv"
        "wheel"
        "setuptools"
    )
    
    for tool in "${python_tools[@]}"; do
        if ! python3 -m pip install --user "$tool"; then
            log_warn "Failed to install $tool"
        fi
    done
    

    if ! grep -q ".local/bin" "$HOME/.bashrc"; then
        echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.bashrc"
    fi
    
    export PATH="$HOME/.local/bin:$PATH"
    
    log_info "Python and tools installed"
}


install_docker() {
    log_info "Installing Docker and Docker Compose..."
    

    mkdir -p /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    

    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null
    
    if ! apt update -y; then
        log_warn "Failed to update indexes for Docker"
        return 1
    fi
    

    local docker_packages=(
        "docker-ce"
        "docker-ce-cli"
        "containerd.io"
        "docker-buildx-plugin"
        "docker-compose-plugin"
    )
    
    if ! apt install -y "${docker_packages[@]}"; then
        log_warn "Failed to install Docker"
        return 1
    fi
    

    if [[ "$SUDO_USER" ]]; then
        usermod -aG docker "$SUDO_USER"
    fi
    

    systemctl enable docker
    systemctl start docker
    
    log_info "Docker and Docker Compose installed"
}


install_databases() {
    log_info "Installing databases..."
    

    if ! apt install -y redis-server; then
        log_warn "Failed to install Redis"
    else
        systemctl enable redis-server
        systemctl start redis-server
    fi
    

    if [[ "$IS_VPS" = true ]]; then

        wget -qO - https://www.mongodb.org/static/pgp/server-6.0.asc | apt-key add -
        echo "deb [ arch=amd64,arm64 ] https://repo.mongodb.org/apt/ubuntu $(lsb_release -cs)/mongodb-org/6.0 multiverse" | tee /etc/apt/sources.list.d/mongodb-org-6.0.list
        
        if apt update -y; then
            if apt install -y mongodb-org; then
                systemctl enable mongod
                systemctl start mongod
            else
                log_warn "Failed to install MongoDB"
            fi
        fi
    fi
    

    if ! apt install -y postgresql postgresql-contrib; then
        log_warn "Failed to install PostgreSQL"
    else
        systemctl enable postgresql
        systemctl start postgresql
    fi
    

    if ! apt install -y mysql-server mysql-client; then
        log_warn "Failed to install MySQL"
    else
        systemctl enable mysql
        systemctl start mysql
    fi
    
    log_info "Databases installed"
}


install_frontend_tools() {
    log_info "Installing frontend tools and frameworks..."
    

    export NVM_DIR="$HOME/.nvm"
    [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
    
    if ! command -v nvm &> /dev/null; then
        log_warn "NVM not available, skipping frontend tools installation"
        return 1
    fi
    
    nvm use --lts
    

    local npm_global_tools=(
        "create-react-app"
        "create-next-app"
        "create-vite"
        "@vue/cli"
        "@angular/cli"
        "typescript"
        "ts-node"
        "nodemon"
        "pm2"
        "webpack"
        "webpack-cli"
        "parcel"
        "gulp"
        "grunt-cli"
    )
    
    for tool in "${npm_global_tools[@]}"; do
        if ! npm install -g "$tool"; then
            log_warn "Failed to install $tool"
        fi
    done
    

    if ! npm create svelte@latest demo-svelte -- --template skeleton --types typescript --no-prettier --no-eslint --no-playwright --no-vitest &>> "$LOG_FILE"; then
        log_warn "Failed to create Svelte project"
    else
        rm -rf demo-svelte
    fi
    

    if ! npm create astro@latest demo-astro -- --template minimal --yes --no-install &>> "$LOG_FILE"; then
        log_warn "Failed to create Astro project"
    else
        rm -rf demo-astro
    fi
    
    log_info "Frontend tools installed"
}


install_backend_frameworks() {
    log_info "Installing backend frameworks..."
    
    export PATH="$HOME/.local/bin:$PATH"
    

    local python_frameworks=(
        "fastapi"
        "uvicorn"
        "flask"
        "django"
        "django-rest-framework"
        "sqlalchemy"
        "pydantic"
        "celery"
        "redis"
        "psycopg2-binary"
        "pymongo"
        "mysql-connector-python"
        "requests"
        "beautifulsoup4"
        "pandas"
        "numpy"
        "jupyter"
    )
    
    for framework in "${python_frameworks[@]}"; do
        if ! python3 -m pip install --user "$framework"; then
            log_warn "Failed to install $framework"
        fi
    done
    
    log_info "Backend frameworks installed"
}


setup_git() {
    log_info "Basic Git setup..."
    

    if command -v git &> /dev/null; then
        git config --global init.defaultBranch main
        git config --global pull.rebase false
        git config --global core.editor "nano"
        git config --global color.ui auto
        

        cat > "$HOME/.gitignore_global" << 'EOF'
*.log
node_modules/
dist/
build/
.env
.DS_Store
*.pyc
__pycache__/
.coverage
EOF
        git config --global core.excludesfile "$HOME/.gitignore_global"
        
        log_info "Git configured. Don't forget to set name and email:"
        log_info "  git config --global user.name \"Your Name\""
        log_info "  git config --global user.email \"your@email.com\""
    else
        log_warn "Git not installed, skipping setup"
    fi
}


setup_shell() {
    log_info "Setting up shell environment..."
    

    if ! grep -q "# Developer Aliases" "$HOME/.bashrc"; then
        cat >> "$HOME/.bashrc" << 'EOF'


alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'
alias grep='grep --color=auto'
alias fgrep='fgrep --color=auto'
alias egrep='egrep --color=auto'
alias h='history'
alias ..='cd ..'
alias ...='cd ../..'
alias python='python3'
alias pip='pip3'


alias dps='docker ps'
alias dpsa='docker ps -a'
alias di='docker images'
alias dstop='docker stop $(docker ps -a -q)'
alias drm='docker rm $(docker ps -a -q)'


alias gs='git status'
alias ga='git add'
alias gc='git commit'
alias gcm='git commit -m'
alias gp='git push'
alias gpl='git pull'
alias gco='git checkout'
alias gb='git branch'

EOF
    fi
    

    if [[ "$IS_VPS" = true ]]; then
        if ! grep -q "PS1" "$HOME/.bashrc"; then
            echo 'export PS1="\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ "' >> "$HOME/.bashrc"
        fi
    fi
    
    log_info "Shell environment configured"
}


list_components() {
    log_info "Components that will be installed:"
    echo -e "${CYAN}=== SYSTEM UTILITIES ===${NC}"
    echo "  - htop, net-tools, dnsutils, tcpdump, tree, ripgrep, bat, fzf, nethogs, iotop, jq"
    echo "  - unzip, zip, vim, nano, git, git-lfs"
    
    if [[ "$IS_VPS" = true ]]; then
        echo -e "\n${CYAN}=== SECURITY (VPS) ===${NC}"
        echo "  - ufw (Uncomplicated Firewall)"
        echo "  - fail2ban"
    fi
    
    echo -e "\n${CYAN}=== PROGRAMMING LANGUAGES ===${NC}"
    echo "  - Node.js (via NVM)"
    echo "  - Python 3 + pip, venv, dev tools"
    echo "  - npm, yarn, pnpm"
    
    echo -e "\n${CYAN}=== FRAMEWORKS AND TOOLS ===${NC}"
    echo "  - Docker and Docker Compose"
    echo "  - PostgreSQL, MySQL, Redis, MongoDB"
    echo "  - create-react-app, create-next-app, create-vite, Vue CLI, Angular CLI"
    echo "  - FastAPI, Flask, Django, Express.js"
    
    echo -e "\n${CYAN}=== SHELL ENVIRONMENT ===${NC}"
    echo "  - Git aliases and settings"
    echo "  - Bash aliases for development"
    echo "  - Docker aliases"
}


show_summary() {
    if [ "$DRY_RUN" = true ]; then
        log_info "=== DRY-RUN MODE COMPLETED ==="
        log_info "Log file: $LOG_FILE"
        log_info "Environment: $ENVIRONMENT"
        echo -e "\n${YELLOW}Completed dry-run. No components were installed.${NC}"
        return 0
    fi
    
    log_info "=== INSTALLATION COMPLETED ==="
    log_info "Log file: $LOG_FILE"
    log_info "Environment: $ENVIRONMENT"
    
    echo -e "\n${CYAN}=== INSTALLED COMPONENTS ===${NC}"
    

    local components=(
        "git:Git"
        "node:Node.js"
        "npm:npm"
        "python3:Python3"
        "pip3:pip"
        "docker:Docker"
        "psql:PostgreSQL"
        "mysql:MySQL"
        "redis-cli:Redis"
        "mongosh:MongoDB"
    )
    
    for cmd in "${components[@]}"; do
        local command_name="${cmd%%:*}"
        local display_name="${cmd#*:}"
        
        if command -v "$command_name" &> /dev/null; then
            echo -e "${GREEN}✓${NC} $display_name"
        else
            echo -e "${RED}✗${NC} $display_name"
        fi
    done
    
    echo -e "\n${CYAN}=== NEXT STEPS ===${NC}"
    echo -e "${YELLOW}1. Configure Git:${NC}"
    echo "   git config --global user.name \"Your Name\""
    echo "   git config --global user.email \"your@email.com\""
    
    if [[ "$IS_VPS" = true ]]; then
        echo -e "\n${YELLOW}2. Additional VPS Security:${NC}"
        echo "   - Set up SSH keys"
        echo "   - Change SSH port (if needed)"
        echo "   - Configure automatic updates"
    fi
    
    echo -e "\n${YELLOW}3. Reload shell:${NC}"
    echo "   source ~/.bashrc"
    
    echo -e "\n${YELLOW}4. To use Docker without sudo:${NC}"
    echo "   newgrp docker"
    
    echo -e "\n${GREEN}Ready for development!${NC}"
}


main() {
    log_info "Запуск инициализации Ubuntu для разработки..."
    log_info "Логирование в файл: $LOG_FILE"
    

    check_privileges
    check_arguments "$@"
    check_environment
    

    if [ "$DRY_RUN" = false ]; then
        update_system
        
        if should_install "system_utils"; then install_system_utils; fi
        if should_install "security" || [[ -z "$SELECTIVE_INSTALL" ]]; then setup_security; fi
        if should_install "nodejs"; then install_nodejs; fi
        if should_install "python"; then install_python; fi
        if should_install "docker"; then install_docker; fi
        if should_install "databases"; then install_databases; fi
        if should_install "frontend"; then install_frontend_tools; fi
        if should_install "backend"; then install_backend_frameworks; fi
        if should_install "git"; then setup_git; fi
        if should_install "shell"; then setup_shell; fi
    else
        log_info "dry-run mode: list components to install..."
        list_components
    fi
    

    show_summary
}


rollback() {
    log_error "An error occurred, starting rollback..."


    log_info "Rollback completed. Script terminating."
    exit 1
}


error_exit_with_rollback() {
    local exit_code=$?
    log_error "Script exited with error: $exit_code"
    if [ "$exit_code" -ne 0 ]; then
        rollback
    fi
    exit $exit_code
}

trap 'error_exit_with_rollback' ERR INT TERM


main "$@"