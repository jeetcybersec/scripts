#!/usr/bin/env bash
#
# Bug Bounty Arsenal Setup — Kali WSL (zsh)
# Categories: Passive Sub Recon | Active Sub Recon | Live Validation |
#             Port Scan | URL Collection | JS Analysis | Vuln Scanners
#
# ADD a new tool later by editing the matching array:
#   - *_GO    : "toolname|go install ..."
#   - *_PIPX  : "toolname|pipx_package"
#   - *_APT   : "toolname|apt_package"
#

set -uo pipefail

# ---------- Colors ----------
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; MAGENTA='\033[0;35m'; NC='\033[0m'

log()  { echo -e "${GREEN}[+]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
err()  { echo -e "${RED}[x]${NC} $1"; }
hdr()  { echo -e "\n${CYAN}=== $1 ===${NC}"; }

# ---------- Global result tracking ----------
declare -a OK_LIST=()
declare -a FAIL_LIST=()

# =====================================================================
# Spinner (pipx-style braille dots)
# =====================================================================
SPINNER_FRAMES=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏')
SPINNER_PID=""

start_spinner() {
    local msg="$1"
    # Hide cursor
    printf '\033[?25l'
    (
        local i=0
        while :; do
            printf "\r${MAGENTA}${SPINNER_FRAMES[$i]}${NC} %s..." "$msg"
            i=$(( (i + 1) % ${#SPINNER_FRAMES[@]} ))
            sleep 0.08
        done
    ) &
    SPINNER_PID=$!
    disown "$SPINNER_PID" 2>/dev/null || true
}

stop_spinner() {
    if [[ -n "$SPINNER_PID" ]]; then
        kill "$SPINNER_PID" 2>/dev/null || true
        wait "$SPINNER_PID" 2>/dev/null || true
        SPINNER_PID=""
    fi
    # Clear line + show cursor
    printf '\r\033[K\033[?25h'
}

# =====================================================================
# Retry wrapper with spinner — up to 3 attempts
# =====================================================================
retry() {
    local desc="$1"; shift
    local attempt=1

    while (( attempt <= 3 )); do
        start_spinner "$desc (attempt $attempt/3)"
        if eval "$@" >/dev/null 2>&1; then
            stop_spinner
            log "✓ $desc"
            OK_LIST+=("$desc")
            return 0
        fi
        stop_spinner
        warn "attempt $attempt/3 failed: $desc"
        attempt=$(( attempt + 1 ))
        sleep 1
    done

    err "✗ FAILED after 3 attempts: $desc"
    FAIL_LIST+=("$desc")
    return 1
}

is_installed() { command -v "$1" >/dev/null 2>&1; }

# =====================================================================
# 0. Prerequisites
# =====================================================================
hdr "Checking prerequisites (Go, pipx, jq)"

if ! command -v go >/dev/null 2>&1; then
    retry "golang" "sudo apt install -y golang"
else
    log "Go already installed: $(go version 2>/dev/null | awk '{print $3}')"
fi

GO_PATH_LINE='export PATH="$PATH:$(go env GOPATH)/bin"'
if ! grep -qF 'go env GOPATH' "$HOME/.zshrc" 2>/dev/null; then
    log "Adding Go bin to ~/.zshrc"
    echo "$GO_PATH_LINE" >> "$HOME/.zshrc"
fi
export PATH="$PATH:$(go env GOPATH 2>/dev/null)/bin"

if ! command -v pipx >/dev/null 2>&1; then
    retry "pipx" "sudo apt install -y pipx"
    pipx ensurepath >/dev/null 2>&1 || true
else
    log "pipx already installed"
fi
export PATH="$HOME/.local/bin:$PATH"

if ! command -v jq >/dev/null 2>&1; then
    retry "jq" "sudo apt install -y jq"
else
    log "jq already installed"
fi

# =====================================================================
# Tool lists — EDIT HERE to add/remove tools
# Format: "display_name|install_args"
# =====================================================================

PASSIVE_GO=(
    "anew|go install -v github.com/tomnomnom/anew@latest"
    "subfaster|go install -v github.com/melvinsh/subfaster/v2/cmd/subfaster@latest"
    "subfinder|go install -v github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest"
    "assetfinder|go install github.com/tomnomnom/assetfinder@latest"
    "chaos|go install -v github.com/projectdiscovery/chaos-client/cmd/chaos@latest"
)
PASSIVE_PIPX=( "subdominator|subdominator" )

ACTIVE_PIPX=( "subcat|subcat" )
ACTIVE_GO=( "puredns|go install github.com/d3mondev/puredns/v2@latest" )

LIVE_APT=( "httpx-toolkit|httpx-toolkit" )

PORT_APT=( "nmap|nmap" "libpcap-dev|libpcap-dev" )
PORT_GO=(
    "naabu|go install -v github.com/projectdiscovery/naabu/v2/cmd/naabu@latest"
    "dnsx|go install -v github.com/projectdiscovery/dnsx/cmd/dnsx@latest"
)

URL_PIPX=( "uro|uro" "waymore|waymore" "arjun|arjun" )
URL_GO=(
    "gau|go install github.com/lc/gau/v2/cmd/gau@latest"
    "waybackurls|go install github.com/tomnomnom/waybackurls@latest"
    "gospider|go install github.com/jaeles-project/gospider@latest"
    "hakrawler|go install github.com/hakluke/hakrawler@latest"
    "qsreplace|go install github.com/tomnomnom/qsreplace@latest"
    "katana|go install github.com/projectdiscovery/katana/cmd/katana@latest"
)
URL_APT=( "paramspider|paramspider" )

JS_GO=(
    "subjs|go install github.com/lc/subjs@latest"
    "mantra|go install github.com/brosck/mantra@latest"
)

VULN_GO=(
    "gf|go install github.com/tomnomnom/gf@latest"
    "dalfox|go install github.com/hahwul/dalfox/v2@latest"
    "kxss|go install github.com/Emoe/kxss@latest"
    "gxss|go install github.com/KathanP19/Gxss@latest"
)

# =====================================================================
# Installer helpers
# =====================================================================
install_go_list() {
    local -n arr=$1
    for entry in "${arr[@]}"; do
        local name="${entry%%|*}"
        local cmd="${entry#*|}"
        if is_installed "$name"; then
            log "⊘ $name already installed — skipping"
            continue
        fi
        retry "$name" "$cmd"
    done
}

install_pipx_list() {
    local -n arr=$1
    for entry in "${arr[@]}"; do
        local name="${entry%%|*}"
        local pkg="${entry#*|}"
        if is_installed "$name"; then
            log "⊘ $name already installed — skipping"
            continue
        fi
        retry "$name" "pipx install $pkg"
    done
}

install_apt_list() {
    local -n arr=$1
    for entry in "${arr[@]}"; do
        local name="${entry%%|*}"
        local pkg="${entry#*|}"
        if dpkg -s "$pkg" >/dev/null 2>&1; then
            log "⊘ $pkg already installed — skipping"
            continue
        fi
        retry "$name" "sudo apt install -y $pkg"
    done
}

# =====================================================================
# Run installs by category
# =====================================================================
hdr "Passive Subdomain Recon"
install_go_list PASSIVE_GO
install_pipx_list PASSIVE_PIPX

hdr "Active Subdomain Recon"
install_pipx_list ACTIVE_PIPX
install_go_list ACTIVE_GO

hdr "Live Validation"
install_apt_list LIVE_APT

hdr "Port Scanning"
install_apt_list PORT_APT
install_go_list PORT_GO

hdr "URL Collection & Analysis"
install_pipx_list URL_PIPX
install_go_list URL_GO
install_apt_list URL_APT

hdr "JS File Analysis"
install_go_list JS_GO

hdr "Vuln Scanners"
install_go_list VULN_GO

# =====================================================================
# GF patterns
# =====================================================================
hdr "GF Patterns"
mkdir -p "$HOME/.gf"
if [[ ! -d "$HOME/.gf/Gf-Patterns" ]]; then
    retry "Gf-Patterns" \
        "git clone https://github.com/1ndianl33t/Gf-Patterns.git $HOME/.gf/Gf-Patterns && cp $HOME/.gf/Gf-Patterns/*.json $HOME/.gf/ 2>/dev/null || true"
else
    log "⊘ Gf-Patterns already present"
fi

# =====================================================================
# urldedupe (git + cmake)
# =====================================================================
hdr "urldedupe (git + cmake)"
if ! is_installed urldedupe; then
    if [[ ! -d "$HOME/tools/urldedupe" ]]; then
        retry "urldedupe clone" \
            "mkdir -p $HOME/tools && git clone https://github.com/ameenmaali/urldedupe.git $HOME/tools/urldedupe"
    fi
    retry "urldedupe build" \
        "cd $HOME/tools/urldedupe && cmake CMakeLists.txt && make && sudo cp urldedupe /usr/local/bin/"
else
    log "⊘ urldedupe already installed"
fi

# =====================================================================
# Special: nuclei (remove Kali apt version, install latest via Go)
# =====================================================================
hdr "nuclei (force latest Go build)"

NUCLEI_PATH="$(command -v nuclei 2>/dev/null || true)"

if [[ -n "$NUCLEI_PATH" ]]; then
    if [[ "$NUCLEI_PATH" == "/usr/bin/nuclei" ]]; then
        warn "Found Kali apt nuclei at $NUCLEI_PATH — removing..."
        if sudo rm -f /usr/bin/nuclei; then
            log "✓ removed /usr/bin/nuclei"
        else
            err "✗ failed to remove /usr/bin/nuclei"
        fi
    else
        log "⊘ nuclei already installed via Go at $NUCLEI_PATH — skipping"
        OK_LIST+=("nuclei (existing Go build)")
    fi
fi

# (Re-check after removal — install only if still missing)
if ! command -v nuclei >/dev/null 2>&1; then
    retry "nuclei" "go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest"
fi

# =====================================================================
# Summary
# =====================================================================
hdr "SUMMARY"
echo -e "${GREEN}Installed / verified (${#OK_LIST[@]}):${NC}"
for t in "${OK_LIST[@]}"; do echo "  ✓ $t"; done

if (( ${#FAIL_LIST[@]} > 0 )); then
    echo -e "\n${RED}Failed after 3 attempts (${#FAIL_LIST[@]}):${NC}"
    for t in "${FAIL_LIST[@]}"; do echo "  ✗ $t"; done
    echo -e "\n${YELLOW}Re-run the script — failed tools will retry.${NC}"
else
    echo -e "\n${GREEN}All tools installed successfully.${NC}"
fi

echo
log "Done. Reload your shell:"
echo "    source ~/.zshrc"
