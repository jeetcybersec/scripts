#!/usr/bin/env bash
# ==============================================================================
#   bb-setup.sh - Web Application Bug Bounty Toolkit Installer
#
#   Author  : jeetcybersec
#   GitHub  : https://github.com/jeetcybersec
#   Version : 2.0.0
#
#   Supported : Debian / Ubuntu / Kali / Parrot / WSL (apt-based), amd64 & arm64
#   Usage     : chmod +x bb-setup.sh && ./bb-setup.sh [options]   (run --help)
#
#   Run as a NORMAL user (not root). sudo is used only where needed.
# ==============================================================================

set -uo pipefail

VERSION="2.0.0"
AUTHOR="jeetcybersec"
GITHUB="https://github.com/jeetcybersec"

# ==============================================================================
#   SETTINGS  (can also be overridden with environment variables)
# ==============================================================================
TOOLS_DIR="${TOOLS_DIR:-$HOME/tools}"            # git-cloned tools
WORDLIST_DIR="${WORDLIST_DIR:-$HOME/wordlists}"  # SecLists, resolvers ...
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"           # wrappers / binaries
export GOPATH="${GOPATH:-$HOME/go}"
GO_MIN_VERSION="1.24"
SPINNER_STYLE="${SPINNER_STYLE:-scope}"          # scope | dots | circle | line
LOG_FILE="$HOME/bb-setup-$(date +%Y%m%d-%H%M%S).log"

# Base packages needed by the installer itself (always installed first)
CORE_PACKAGES=(
    build-essential git curl wget unzip jq ca-certificates zsh
    python3 python3-pip python3-venv pipx
    libpcap-dev libssl-dev zlib1g-dev
    whois dnsutils net-tools
)

# ==============================================================================
#   TOOL REGISTRY  -  ADD / REMOVE / EDIT TOOLS HERE
# ------------------------------------------------------------------------------
#   One tool per line:   type | name | source | extra
#
#   type      what it does                                  source               extra
#   --------  --------------------------------------------  -------------------  -----------------------------
#   apt       apt-get install                               package(s) *         -
#   go        go install                                    module@version       -
#   pipx      pipx install (isolated python CLI)            pypi name / git+URL  -
#   gitpy     git clone + venv + wrapper in ~/.local/bin    git URL              main script (e.g. tool.py)
#   git       git clone into ~/tools, optional build step   git URL              build cmd (runs in repo dir)
#   custom    call a bash function you write below          function name        -
#   wordlist  clone (.git URL) or download into ~/wordlists git URL / file URL   -
#
#   * apt: several packages separated by spaces = alternatives (first that works wins)
#
#   - "name" is the command name; it's used to detect if the tool is already installed
#   - Lines starting with # are ignored -> comment a line out to disable a tool
#   - Build commands can use: $BIN_DIR $TOOLS_DIR $WORDLIST_DIR $GOPATH $ARCH $SUDO
#   - Extra tools can also live in ~/.config/bb-setup/tools.conf (same format),
#     or be passed with --tools-file FILE. Entries there override ones here.
# ==============================================================================
TOOLS=$(cat <<'EOF'
# ---- System packages ---------------------------------------------------------
apt      | nmap               | nmap
apt      | sqlmap             | sqlmap
apt      | whatweb            | whatweb
apt      | nikto              | nikto
apt      | masscan            | masscan
apt      | chromium           | chromium chromium-browser

# ---- ProjectDiscovery --------------------------------------------------------
go       | subfinder          | github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest
go       | httpx              | github.com/projectdiscovery/httpx/cmd/httpx@latest
go       | nuclei             | github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest
go       | naabu              | github.com/projectdiscovery/naabu/v2/cmd/naabu@latest
go       | katana             | github.com/projectdiscovery/katana/cmd/katana@latest
go       | dnsx               | github.com/projectdiscovery/dnsx/cmd/dnsx@latest
go       | tlsx               | github.com/projectdiscovery/tlsx/cmd/tlsx@latest
go       | alterx             | github.com/projectdiscovery/alterx/cmd/alterx@latest
go       | shuffledns         | github.com/projectdiscovery/shuffledns/cmd/shuffledns@latest
go       | mapcidr            | github.com/projectdiscovery/mapcidr/cmd/mapcidr@latest
go       | asnmap             | github.com/projectdiscovery/asnmap/cmd/asnmap@latest
go       | cdncheck           | github.com/projectdiscovery/cdncheck/cmd/cdncheck@latest
go       | uncover            | github.com/projectdiscovery/uncover/cmd/uncover@latest
go       | urlfinder          | github.com/projectdiscovery/urlfinder/cmd/urlfinder@latest
go       | notify             | github.com/projectdiscovery/notify/cmd/notify@latest
go       | interactsh-client  | github.com/projectdiscovery/interactsh/cmd/interactsh-client@latest

# ---- Subdomains / recon ------------------------------------------------------
go       | amass              | github.com/owasp-amass/amass/v4/...@latest
go       | assetfinder        | github.com/tomnomnom/assetfinder@latest
go       | puredns            | github.com/d3mondev/puredns/v2@latest
go       | github-subdomains  | github.com/gwen001/github-subdomains@latest
go       | subzy              | github.com/PentestPad/subzy@latest
go       | httprobe           | github.com/tomnomnom/httprobe@latest
go       | gowitness          | github.com/sensepost/gowitness@latest
go       | subfaster          | github.com/melvinsh/subfaster/v2/cmd/subfaster@latest

# ---- URLs / crawling / JS ----------------------------------------------------
go       | waybackurls        | github.com/tomnomnom/waybackurls@latest
go       | gau                | github.com/lc/gau/v2/cmd/gau@latest
go       | hakrawler          | github.com/hakluke/hakrawler@latest
go       | gospider           | github.com/jaeles-project/gospider@latest
go       | cariddi            | github.com/edoardottt/cariddi/cmd/cariddi@latest
go       | subjs              | github.com/lc/subjs@latest
go       | getJS              | github.com/003random/getJS/v2@latest
go       | jsluice            | github.com/BishopFox/jsluice/cmd/jsluice@latest

# ---- Fuzzing / vulnerabilities -----------------------------------------------
go       | ffuf               | github.com/ffuf/ffuf/v2@latest
go       | gobuster           | github.com/OJ/gobuster/v3@latest
go       | dalfox             | github.com/hahwul/dalfox/v2@latest
go       | kxss               | github.com/Emoe/kxss@latest
go       | Gxss               | github.com/KathanP19/Gxss@latest
go       | crlfuzz            | github.com/dwisiswant0/crlfuzz/cmd/crlfuzz@latest
go       | byp4xx             | github.com/lobuhi/byp4xx@latest
go       | meg                | github.com/tomnomnom/meg@latest

# ---- Utilities ---------------------------------------------------------------
go       | anew               | github.com/tomnomnom/anew@latest
go       | qsreplace          | github.com/tomnomnom/qsreplace@latest
go       | unfurl             | github.com/tomnomnom/unfurl@latest
go       | gf                 | github.com/tomnomnom/gf@latest

# ---- Python (pipx) -----------------------------------------------------------
pipx     | arjun              | arjun
pipx     | uro                | uro
pipx     | waymore            | waymore
pipx     | wafw00f            | wafw00f
pipx     | dirsearch          | dirsearch
pipx     | xnLinkFinder       | git+https://github.com/xnl-h4ck3r/xnLinkFinder.git
pipx     | paramspider        | git+https://github.com/devanshbatham/ParamSpider.git
pipx     | ghauri             | git+https://github.com/r0oth3x49/ghauri.git
pipx     | subdominator       | subdominator
pipx     | subcat             | subcat

# ---- Git + venv python tools -------------------------------------------------
gitpy    | linkfinder         | https://github.com/GerbenJavado/LinkFinder.git     | linkfinder.py
gitpy    | secretfinder       | https://github.com/m4ll0k/SecretFinder.git         | SecretFinder.py
gitpy    | xsstrike           | https://github.com/s0md3v/XSStrike.git             | xsstrike.py
gitpy    | corsy              | https://github.com/s0md3v/Corsy.git                | corsy.py
gitpy    | smuggler           | https://github.com/defparam/smuggler.git           | smuggler.py
gitpy    | commix             | https://github.com/commixproject/commix.git        | commix.py

# ---- Git repos with a build step ---------------------------------------------
git      | massdns            | https://github.com/blechschmidt/massdns.git        | make && install -m 755 bin/massdns "$BIN_DIR/massdns"

# ---- Custom installers (functions defined below) -----------------------------
custom   | feroxbuster        | install_feroxbuster
custom   | trufflehog         | install_trufflehog
custom   | findomain          | install_findomain

# ---- Wordlists (skip with --no-wordlists) ------------------------------------
wordlist | SecLists              | https://github.com/danielmiessler/SecLists.git
wordlist | resolvers.txt         | https://raw.githubusercontent.com/trickest/resolvers/main/resolvers.txt
wordlist | resolvers-trusted.txt | https://raw.githubusercontent.com/trickest/resolvers/main/resolvers-trusted.txt
EOF
)

# ==============================================================================
#   CUSTOM INSTALLERS
# ------------------------------------------------------------------------------
#   For tools that need special steps. Rules:
#     - output is captured automatically (shown in the log, spinner on screen)
#     - return 0 on success, non-zero on failure
#     - available vars: $BIN_DIR $TOOLS_DIR $WORDLIST_DIR $GOPATH $ARCH $SUDO
#   Then register it in the table:   custom | <command-name> | <function-name>
# ==============================================================================
install_feroxbuster() {
    cd /tmp && curl -fsSL https://raw.githubusercontent.com/epi052/feroxbuster/main/install-nix.sh \
        | bash -s "$BIN_DIR"
}

install_trufflehog() {
    curl -fsSL https://raw.githubusercontent.com/trufflesecurity/trufflehog/main/scripts/install.sh \
        | sh -s -- -b "$BIN_DIR"
}

install_findomain() {
    local zip="findomain-linux.zip" rc
    [[ $ARCH == arm64 ]] && zip="findomain-aarch64.zip"
    curl -fsSL -o /tmp/findomain.zip "https://github.com/findomain/findomain/releases/latest/download/$zip" \
        && unzip -o /tmp/findomain.zip -d /tmp/findomain \
        && install -m 755 /tmp/findomain/findomain "$BIN_DIR/findomain"
    rc=$?
    rm -rf /tmp/findomain /tmp/findomain.zip
    return $rc
}

# ##############################################################################
#   INTERNALS - you normally don't need to edit anything below this line
# ##############################################################################

TYPE_ORDER=(apt go pipx gitpy git custom wordlist)
declare -A TYPE_LABEL=(
    [apt]="System packages (apt)"
    [go]="Go tools"
    [pipx]="Python tools (pipx)"
    [gitpy]="Git-based Python tools"
    [git]="Git repos (clone + build)"
    [custom]="Custom installers"
    [wordlist]="Wordlists & resolvers"
)

INSTALL_WORDLISTS=1
INSTALL_APT=1
SET_ZSH=1
FORCE=0
LIST_ONLY=0
ONLY_TYPES=""
EXTRA_TOOL_FILES=()
USER_TOOLS_CONF="$HOME/.config/bb-setup/tools.conf"

REG_TYPE=() REG_NAME=() REG_SRC=() REG_EXTRA=()
INSTALLED=() SKIPPED=() FAILED=()
SPIN_PID="" SUDO_KEEPALIVE_PID="" SUDO="" ARCH=""

# ------------------------------------------------------------------------ ui ---
if [[ -t 1 ]]; then
    IS_TTY=1
    R=$'\e[31m' G=$'\e[32m' Y=$'\e[33m' B=$'\e[34m' M=$'\e[35m' C=$'\e[36m'
    BOLD=$'\e[1m' DIM=$'\e[2m' N=$'\e[0m'
else
    IS_TTY=0
    R='' G='' Y='' B='' M='' C='' BOLD='' DIM='' N=''
fi

info()    { printf '%s[*]%s %s\n' "$B" "$N" "$*"; }
ok()      { printf '%s[+]%s %s\n' "$G" "$N" "$*"; }
warn()    { printf '%s[!]%s %s\n' "$Y" "$N" "$*"; }
err()     { printf '%s[-]%s %s\n' "$R" "$N" "$*" >&2; }
section() { printf '\n%s%s==> %s%s\n' "$BOLD" "$C" "$*" "$N"; }
have()    { command -v "$1" >/dev/null 2>&1; }
version_ge() { [[ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" == "$2" ]]; }
skip_tool()  { printf '%s[=]%s %-24s %salready installed%s\n' "$Y" "$N" "$1" "$DIM" "$N"; SKIPPED+=("$1"); }

setup_spinner() {
    local loc="${LC_ALL:-${LC_CTYPE:-${LANG:-}}}"
    if [[ ! $loc =~ [Uu][Tt][Ff]-?8 ]]; then SPINNER_STYLE="line"; fi
    case "$SPINNER_STYLE" in
        scope)  SPIN_FRAMES=("◜" "◠" "◝" "◞" "◡" "◟") ;;
        dots)   SPIN_FRAMES=("⠋" "⠙" "⠹" "⠸" "⠼" "⠴" "⠦" "⠧" "⠇" "⠏") ;;
        circle) SPIN_FRAMES=("◐" "◓" "◑" "◒") ;;
        *)      SPIN_FRAMES=("|" "/" "-" "\\") ;;
    esac
}

# spin "label" command [args...]
#   Runs the command in the background (output -> log file) while an animated
#   spinner + elapsed timer is shown. Prints a done/failed line at the end.
spin() {
    local label="$1"; shift
    local start=$SECONDS rc i=0 n=${#SPIN_FRAMES[@]}
    printf '\n========== [%s] %s ==========\n' "$(date +%T)" "$label" >>"$LOG_FILE"

    if [[ $IS_TTY -eq 1 ]]; then
        "$@" >>"$LOG_FILE" 2>&1 </dev/null &
        SPIN_PID=$!
        printf '\e[?25l'   # hide cursor
        while kill -0 "$SPIN_PID" 2>/dev/null; do
            printf '\r%s[%s]%s %-24s %s%ds%s\e[K' \
                "$M" "${SPIN_FRAMES[i % n]}" "$N" "$label" "$DIM" $((SECONDS - start)) "$N"
            i=$((i + 1))
            sleep 0.1
        done
        wait "$SPIN_PID"; rc=$?
        SPIN_PID=""
        printf '\r\e[K\e[?25h'   # clear line, show cursor
    else
        "$@" >>"$LOG_FILE" 2>&1 </dev/null; rc=$?
    fi

    local t=$((SECONDS - start))
    if [[ $rc -eq 0 ]]; then
        printf '%s[+]%s %-24s %sdone%s %s(%ds)%s\n' "$G" "$N" "$label" "$G" "$N" "$DIM" "$t" "$N"
    else
        printf '%s[-]%s %-24s %sfailed%s %s(%ds)%s\n' "$R" "$N" "$label" "$R" "$N" "$DIM" "$t" "$N"
    fi
    return $rc
}

banner() {
    printf '%s%s' "$C" "$BOLD"
    cat <<'EOF'
   _     _                       _
  | |__ | |__        ___  ___ | |_ _   _ _ __
  | '_ \| '_ \ _____/ __|/ _ \| __| | | | '_ \
  | |_) | |_) |_____\__ \  __/| |_| |_| | |_) |
  |_.__/|_.__/      |___/\___| \__|\__,_| .__/
        Web Bug Bounty Toolkit Installer|_|
EOF
    printf '%s' "$N"
    printf '  %s----------------------------------------------%s\n' "$DIM" "$N"
    printf '   %sAuthor%s  : %s%s%s\n' "$BOLD" "$N" "$M" "$AUTHOR" "$N"
    printf '   %sGitHub%s  : %s\n' "$BOLD" "$N" "$GITHUB"
    printf '   %sVersion%s : %s\n' "$BOLD" "$N" "$VERSION"
    printf '  %s----------------------------------------------%s\n' "$DIM" "$N"
}

usage() {
    cat <<EOF
bb-setup.sh v$VERSION - Web bug bounty toolkit installer
Author: $AUTHOR ($GITHUB)

Usage: ./bb-setup.sh [options]

  --only TYPES        Install only these types (comma separated)
                      types: ${TYPE_ORDER[*]}
  --tools-file FILE   Load extra tools from FILE (same format as the TOOLS table)
  --list              Show every tool in the registry and exit
  --no-apt            Skip system packages (apt)
  --no-wordlists      Skip wordlists (SecLists ~1.5 GB, resolvers)
  --no-zsh            Don't make zsh the default shell
  --update            Reinstall / update tools that are already installed
  -v, --version       Show version
  -h, --help          Show this help

Env overrides: TOOLS_DIR WORDLIST_DIR BIN_DIR GOPATH SPINNER_STYLE (scope|dots|circle|line)

Examples:
  ./bb-setup.sh
  ./bb-setup.sh --only go,pipx --update
  SPINNER_STYLE=dots ./bb-setup.sh --no-wordlists
EOF
    exit 0
}

# ------------------------------------------------------------------ cleanup ---
cleanup() {
    [[ -n $SPIN_PID ]] && kill "$SPIN_PID" 2>/dev/null
    [[ -n $SUDO_KEEPALIVE_PID ]] && kill "$SUDO_KEEPALIVE_PID" 2>/dev/null
    [[ $IS_TTY -eq 1 ]] && printf '\e[?25h'   # always restore cursor
}
trap cleanup EXIT
trap 'printf "\n"; err "Interrupted by user"; exit 130' INT TERM

# ----------------------------------------------------------------- arguments ---
parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --only)         ONLY_TYPES="${2:-}"; shift ;;
            --tools-file)   EXTRA_TOOL_FILES+=("${2:-}"); shift ;;
            --list)         LIST_ONLY=1 ;;
            --no-apt)       INSTALL_APT=0 ;;
            --no-wordlists) INSTALL_WORDLISTS=0 ;;
            --no-zsh)       SET_ZSH=0 ;;
            --update)       FORCE=1 ;;
            -v|--version)   echo "bb-setup.sh v$VERSION by $AUTHOR"; exit 0 ;;
            -h|--help)      usage ;;
            *) err "Unknown option: $1"; echo; usage ;;
        esac
        shift
    done

    if [[ -n $ONLY_TYPES ]]; then
        local t
        IFS=',' read -ra _only <<<"$ONLY_TYPES"
        for t in "${_only[@]}"; do
            [[ -n ${TYPE_LABEL[$t]+x} ]] || { err "Unknown type in --only: $t"; exit 1; }
        done
    fi
}

type_enabled() { [[ -z $ONLY_TYPES || ",$ONLY_TYPES," == *",$1,"* ]]; }

# ------------------------------------------------------------------ registry ---
# load_registry <source-label>   (reads the table from stdin)
load_registry() {
    local label="$1" line lineno=0 type name src extra i found
    while IFS= read -r line || [[ -n $line ]]; do
        lineno=$((lineno + 1))
        line="${line%%#*}"                         # strip comments
        [[ -z ${line//[[:space:]]/} ]] && continue
        IFS='|' read -r type name src extra <<<"$line"
        read -r type  <<<"$type"                   # trim whitespace
        read -r name  <<<"$name"
        read -r src   <<<"$src"
        read -r extra <<<"${extra:-}"

        if [[ -z ${TYPE_LABEL[$type]+x} ]]; then
            warn "$label:$lineno unknown type '$type' - skipped"; continue
        fi
        if [[ -z $name || -z $src ]]; then
            warn "$label:$lineno missing name or source - skipped"; continue
        fi
        if [[ $type == gitpy && -z $extra ]]; then
            warn "$label:$lineno gitpy '$name' needs a script name - skipped"; continue
        fi

        found=0                                    # same type+name -> override
        for i in "${!REG_NAME[@]}"; do
            if [[ ${REG_TYPE[i]} == "$type" && ${REG_NAME[i]} == "$name" ]]; then
                REG_SRC[i]="$src"; REG_EXTRA[i]="$extra"; found=1; break
            fi
        done
        if [[ $found -eq 0 ]]; then
            REG_TYPE+=("$type"); REG_NAME+=("$name"); REG_SRC+=("$src"); REG_EXTRA+=("$extra")
        fi
    done
}

build_registry() {
    load_registry "TOOLS" < <(printf '%s\n' "$TOOLS")
    if [[ -f $USER_TOOLS_CONF ]]; then
        load_registry "$USER_TOOLS_CONF" <"$USER_TOOLS_CONF"
    fi
    local f
    for f in "${EXTRA_TOOL_FILES[@]+"${EXTRA_TOOL_FILES[@]}"}"; do
        [[ -f $f ]] || { err "Tools file not found: $f"; exit 1; }
        load_registry "$f" <"$f"
    done
}

list_registry() {
    local type i count total=0
    for type in "${TYPE_ORDER[@]}"; do
        count=0
        for i in "${!REG_TYPE[@]}"; do [[ ${REG_TYPE[i]} == "$type" ]] && count=$((count + 1)); done
        [[ $count -eq 0 ]] && continue
        section "${TYPE_LABEL[$type]} ($count)"
        for i in "${!REG_TYPE[@]}"; do
            [[ ${REG_TYPE[i]} == "$type" ]] || continue
            printf '  %-22s %s%s%s\n' "${REG_NAME[i]}" "$DIM" "${REG_SRC[i]}" "$N"
        done
        total=$((total + count))
    done
    printf '\n%sTotal: %d tools%s\n' "$BOLD" "$total" "$N"
}

# ---------------------------------------------------------------- preflight ---
preflight() {
    section "Preflight checks"

    have apt-get || { err "This script supports apt-based distros only (Debian/Ubuntu/Kali/Parrot)."; exit 1; }
    [[ -r /etc/os-release ]] && . /etc/os-release && info "OS   : ${PRETTY_NAME:-unknown}"

    case "$(uname -m)" in
        x86_64|amd64)  ARCH=amd64 ;;
        aarch64|arm64) ARCH=arm64 ;;
        *) err "Unsupported architecture: $(uname -m)"; exit 1 ;;
    esac
    info "Arch : $ARCH"
    info "Log  : $LOG_FILE"

    if [[ $EUID -eq 0 ]]; then
        SUDO=""
        warn "Running as root - tools will be installed into $HOME"
    else
        have sudo || { err "sudo is required."; exit 1; }
        SUDO="sudo"
        info "Requesting sudo access..."
        sudo -v || exit 1
        ( while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) 2>/dev/null &
        SUDO_KEEPALIVE_PID=$!
    fi

    mkdir -p "$TOOLS_DIR" "$BIN_DIR" "$GOPATH/bin" "$WORDLIST_DIR"
    export PATH="/usr/local/go/bin:$GOPATH/bin:$BIN_DIR:$PATH"
    export BIN_DIR TOOLS_DIR WORDLIST_DIR ARCH SUDO
}

# --------------------------------------------------------------- installers ---
apt_get()         { $SUDO env DEBIAN_FRONTEND=noninteractive apt-get "$@"; }
apt_install_any() { local p; for p in "$@"; do apt_get install -y "$p" && return 0; done; return 1; }
apt_is_installed() {
    local p
    for p in "$@"; do
        dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'ok installed' && return 0
    done
    return 1
}

go_install()   { go install -v "$1" || go install -v "$1"; }   # one retry (flaky proxies)
pipx_install() { pipx install --force "$1"; }

git_clone_or_pull() {   # <repo> <dir>
    if [[ -d $2/.git ]]; then git -C "$2" pull --ff-only
    else git clone --depth 1 "$1" "$2"; fi
}

gitpy_install() {       # <name> <repo> <script>
    local name="$1" repo="$2" script="$3" dir="$TOOLS_DIR/$1"
    git_clone_or_pull "$repo" "$dir" || return 1
    python3 -m venv "$dir/.venv" || return 1
    "$dir/.venv/bin/pip" install --upgrade pip setuptools
    if [[ -f $dir/requirements.txt ]]; then
        "$dir/.venv/bin/pip" install -r "$dir/requirements.txt" || return 1
    fi
    [[ -f $dir/$script ]] || { echo "script not found: $dir/$script"; return 1; }
    cat >"$BIN_DIR/$name" <<EOF
#!/usr/bin/env bash
exec "$dir/.venv/bin/python" "$dir/$script" "\$@"
EOF
    chmod +x "$BIN_DIR/$name"
}

git_install() {         # <name> <repo> [build-cmd]
    local dir="$TOOLS_DIR/$1"
    git_clone_or_pull "$2" "$dir" || return 1
    if [[ -n ${3:-} ]]; then
        ( cd "$dir" && bash -c "$3" ) || return 1
    fi
}

wordlist_install() {    # <name> <url>
    local dest="$WORDLIST_DIR/$1"
    if [[ $2 == *.git ]]; then
        git_clone_or_pull "$2" "$dest"
    else
        curl -fsSL -o "$dest.tmp" "$2" && mv -f "$dest.tmp" "$dest"
    fi
}

is_installed() {        # <type> <name> <src> <extra>
    local type="$1" name="$2" src="$3" extra="$4" alts
    case "$type" in
        apt)      read -ra alts <<<"$src"; apt_is_installed "${alts[@]}" ;;
        go)       [[ -x $GOPATH/bin/$name ]] ;;   # GOPATH only (pip 'httpx' can shadow it)
        pipx)     have "$name" ;;
        gitpy)    [[ -x $BIN_DIR/$name && -d $TOOLS_DIR/$name ]] ;;
        git)      if [[ -n $extra ]]; then have "$name"; else [[ -d $TOOLS_DIR/$name ]]; fi ;;
        custom)   have "$name" ;;
        wordlist) [[ -e $WORDLIST_DIR/$name ]] ;;
        *)        return 1 ;;
    esac
}

install_one() {         # <type> <name> <src> <extra>
    local type="$1" name="$2" src="$3" extra="$4" alts
    case "$type" in
        apt)      read -ra alts <<<"$src"; spin "$name" apt_install_any "${alts[@]}" ;;
        go)       spin "$name" go_install "$src" ;;
        pipx)     spin "$name" pipx_install "$src" ;;
        gitpy)    spin "$name" gitpy_install "$name" "$src" "$extra" ;;
        git)      spin "$name" git_install "$name" "$src" "$extra" ;;
        custom)
            if ! declare -F "$src" >/dev/null; then
                err "$name: function '$src' is not defined"; return 1
            fi
            spin "$name" "$src" ;;
        wordlist) spin "$name" wordlist_install "$name" "$src" ;;
    esac
}

type_ready() {          # prerequisites per type
    case "$1" in
        go)   have go   || { err "Go is not available - skipping Go tools"; return 1; } ;;
        pipx) have pipx || { err "pipx is not available - skipping pipx tools"; return 1; } ;;
    esac
    return 0
}

install_registry() {
    local type i idx
    for type in "${TYPE_ORDER[@]}"; do
        type_enabled "$type" || continue
        [[ $type == apt      && $INSTALL_APT -eq 0 ]]       && continue
        [[ $type == wordlist && $INSTALL_WORDLISTS -eq 0 ]] && continue

        idx=()
        for i in "${!REG_TYPE[@]}"; do [[ ${REG_TYPE[i]} == "$type" ]] && idx+=("$i"); done
        [[ ${#idx[@]} -eq 0 ]] && continue

        section "${TYPE_LABEL[$type]} (${#idx[@]})"
        if ! type_ready "$type"; then
            for i in "${idx[@]}"; do FAILED+=("${REG_NAME[i]}"); done
            continue
        fi

        for i in "${idx[@]}"; do
            if [[ $FORCE -eq 0 ]] && is_installed "${REG_TYPE[i]}" "${REG_NAME[i]}" "${REG_SRC[i]}" "${REG_EXTRA[i]}"; then
                skip_tool "${REG_NAME[i]}"; continue
            fi
            if install_one "${REG_TYPE[i]}" "${REG_NAME[i]}" "${REG_SRC[i]}" "${REG_EXTRA[i]}"; then
                INSTALLED+=("${REG_NAME[i]}")
            else
                FAILED+=("${REG_NAME[i]}")
            fi
        done
    done
}

# ------------------------------------------------------------ setup stages ---
install_core_packages() {
    section "Core packages"
    spin "apt update" apt_get update -y || warn "apt update reported errors (see log)"
    spin "core packages" apt_get install -y "${CORE_PACKAGES[@]}" \
        || err "Some core packages failed - check $LOG_FILE"
    if ! have pipx; then   # fallback if the distro has no pipx package
        spin "pipx (pip)" bash -c 'python3 -m pip install --user pipx || python3 -m pip install --user --break-system-packages pipx'
    fi
}

set_default_shell() {
    section "Default shell (zsh)"
    if ! have zsh; then
        spin "zsh" apt_get install -y zsh || { err "Could not install zsh"; FAILED+=("zsh"); return; }
    fi

    local zsh_path user current
    zsh_path="$(command -v zsh)"
    user="$(id -un)"
    current="$(getent passwd "$user" | cut -d: -f7)"

    # create a minimal .zshrc so zsh doesn't start the first-run wizard
    if [[ ! -f $HOME/.zshrc ]]; then
        cat >"$HOME/.zshrc" <<'EOF'
# ~/.zshrc - created by bb-setup (jeetcybersec)
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt SHARE_HISTORY HIST_IGNORE_DUPS
autoload -Uz compinit && compinit
PROMPT='%F{cyan}%n@%m%f:%F{blue}%~%f %# '
EOF
        ok "Created ~/.zshrc"
    fi

    if [[ $(basename "$current") == zsh ]]; then
        ok "zsh is already the default shell ($current)"
        return
    fi

    grep -qxF "$zsh_path" /etc/shells 2>/dev/null \
        || echo "$zsh_path" | $SUDO tee -a /etc/shells >/dev/null

    if $SUDO chsh -s "$zsh_path" "$user" >>"$LOG_FILE" 2>&1 \
       || $SUDO usermod -s "$zsh_path" "$user" >>"$LOG_FILE" 2>&1; then
        ok "Default shell changed: ${current:-unknown} -> $zsh_path"
        warn "Log out and back in (or run 'exec zsh') to start using zsh"
    else
        err "Could not change default shell - run manually: chsh -s $zsh_path"
        FAILED+=("default-shell")
    fi
}

configure_path() {
    section "Configuring shell PATH"
    local marker='# >>> bb-setup >>>' rc block
    block=$(cat <<'EOF'
# >>> bb-setup >>>  (jeetcybersec)
export GOPATH="$HOME/go"
export PATH="/usr/local/go/bin:$GOPATH/bin:$HOME/.local/bin:$PATH"
# <<< bb-setup <<<
EOF
)
    [[ -f $HOME/.bashrc || -f $HOME/.zshrc ]] || touch "$HOME/.bashrc"
    for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
        [[ -f $rc ]] || continue
        if grep -qF "$marker" "$rc"; then
            ok "PATH already configured in $(basename "$rc")"
        else
            printf '\n%s\n' "$block" >>"$rc"
            ok "PATH added to $(basename "$rc")"
        fi
    done
}

go_setup() {            # <go-version>
    local tgz="/tmp/$1.linux-$ARCH.tar.gz" rc
    curl -fsSL -o "$tgz" "https://go.dev/dl/$1.linux-$ARCH.tar.gz" \
        && $SUDO rm -rf /usr/local/go \
        && $SUDO tar -C /usr/local -xzf "$tgz"
    rc=$?
    rm -f "$tgz"
    return $rc
}

install_go() {
    section "Go toolchain"
    local cur="" latest
    have go && cur="$(go version | awk '{print $3}' | sed 's/^go//')"

    if [[ -n $cur ]] && version_ge "$cur" "$GO_MIN_VERSION"; then
        ok "Go $cur already installed"; return 0
    fi
    [[ -n $cur ]] && warn "Go $cur is older than $GO_MIN_VERSION - upgrading"

    latest="$(curl -fsSL 'https://go.dev/VERSION?m=text' | head -n1)"
    [[ $latest == go* ]] || { err "Could not determine latest Go version"; FAILED+=("go"); return 1; }

    if spin "$latest" go_setup "$latest"; then
        hash -r; INSTALLED+=("go")
    else
        FAILED+=("go"); return 1
    fi
}

gf_patterns_install() {
    local tmp; tmp="$(mktemp -d)"
    mkdir -p "$HOME/.gf"
    git clone --depth 1 https://github.com/tomnomnom/gf.git "$tmp/gf" \
        && cp "$tmp"/gf/examples/*.json "$HOME/.gf/"
    git clone --depth 1 https://github.com/1ndianl33t/Gf-Patterns.git "$tmp/patterns" \
        && cp "$tmp"/patterns/*.json "$HOME/.gf/"
    rm -rf "$tmp"
    ls "$HOME/.gf"/*.json >/dev/null 2>&1
}

post_install() {
    section "Post-install"
    have gf     && spin "gf patterns" gf_patterns_install
    have nuclei && spin "nuclei templates" nuclei -update-templates -silent
    if [[ -x $GOPATH/bin/naabu ]] && have setcap; then
        # lets naabu SYN-scan without sudo
        spin "naabu capabilities" $SUDO setcap cap_net_raw,cap_net_admin+eip "$GOPATH/bin/naabu"
    fi
}

summary() {
    section "Summary"
    printf '  %sInstalled:%s %d   %sAlready present:%s %d   %sFailed:%s %d\n' \
        "$G" "$N" "${#INSTALLED[@]}" "$Y" "$N" "${#SKIPPED[@]}" "$R" "$N" "${#FAILED[@]}"
    if [[ ${#FAILED[@]} -gt 0 ]]; then
        printf '\n  %sFailed:%s %s\n' "$R" "$N" "${FAILED[*]}"
        printf '  Details in log: %s\n' "$LOG_FILE"
    fi
    cat <<EOF

  Tools dir    : $TOOLS_DIR
  Wordlists    : $WORDLIST_DIR
  Go binaries  : $GOPATH/bin
  Other bins   : $BIN_DIR

  ${BOLD}Next:${N} start a new shell ->  ${C}exec zsh${N}
  API keys     : ~/.config/subfinder/provider-config.yaml
                 ~/.config/notify/provider-config.yaml

  ${DIM}Happy hunting!  -  ${AUTHOR}  |  ${GITHUB}${N}
EOF
}

# ---------------------------------------------------------------------- main ---
main() {
    parse_args "$@"
    setup_spinner
    build_registry

    if [[ $LIST_ONLY -eq 1 ]]; then list_registry; exit 0; fi

    banner
    preflight
    [[ $INSTALL_APT -eq 1 ]] && install_core_packages
    [[ $SET_ZSH -eq 1 ]]     && set_default_shell
    configure_path
    if type_enabled go; then install_go; fi
    install_registry
    post_install
    summary
}

main "$@"
