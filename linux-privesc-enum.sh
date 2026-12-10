#!/usr/bin/env bash
#
# linux-privesc-enum.sh

set -u
set -o pipefail

VERSION="1.0"

for _candidate_locale in C.utf8 C.UTF-8 en_US.UTF-8 en_US.utf8; do
    if locale -a 2>/dev/null | grep -qix "$_candidate_locale"; then
        export LC_ALL="$_candidate_locale"
        break
    fi
done
unset _candidate_locale

if [[ -t 1 && ${TERM:-dumb} != dumb ]]; then
    BOLD=$'\e[1m'
    DIM=$'\e[2m'
    RED=$'\e[31m'
    GREEN=$'\e[32m'
    YELLOW=$'\e[33m'
    BLUE=$'\e[34m'
    MAGENTA=$'\e[35m'
    CYAN=$'\e[36m'
    WHITE=$'\e[97m'
    RESET=$'\e[0m'
    UNICODE_OK=1
else
    BOLD='' DIM='' RED='' GREEN='' YELLOW='' BLUE='' MAGENTA='' CYAN='' WHITE='' RESET=''
    UNICODE_OK=0
fi

if [[ "$UNICODE_OK" -eq 1 ]]; then
    H='─'; V='│'; TL='┌'; TR='┐'; BL='└'; BR='┘'
else
    H='-'; V='|'; TL='+'; TR='+'; BL='+'; BR='+'
fi

Banner() {
    local title=$1
    local min_width=50
    local title_len=${#title}
    local width=$(( title_len + 4 ))
    (( width < min_width )) && width=$min_width

    printf '\n%s%s' "$CYAN" "$TL"
    printf '%*s' "$width" '' | tr ' ' "$H"
    printf '%s%s\n' "$TR" "$RESET"

    printf '%s%s%s  %s%s%s\n' "$CYAN" "$V" "$RESET" "$BOLD$WHITE" "$title" "$RESET"

    printf '%s%s' "$CYAN" "$BL"
    printf '%*s' "$width" '' | tr ' ' "$H"
    printf '%s%s\n\n' "$BR" "$RESET"
}

Label() {
    printf '%s%s▸ %s%s\n' "$BOLD" "$BLUE" "$1" "$RESET"
}

Show() {
    local label=$1
    shift

    Label "$label"

    local output
    if output=$("$@" 2>&1); then
        if [[ -z "$output" ]]; then
            printf '  %s(empty)%s\n' "$DIM" "$RESET"
        else
            printf '%s\n' "$output" | sed 's/^/  /'
        fi
    else
        printf '  %s[-] Failed to run: %s%s\n' "$YELLOW" "$label" "$RESET"
    fi
    printf '\n'
}

Status() {
    local kind=$1
    local msg=$2
    local icon color

    case "$kind" in
        ok)   icon="[+]"; color="$GREEN" ;;
        warn) icon="[!]"; color="$YELLOW" ;;
        crit) icon="[!]"; color="$RED" ;;
        *)    icon="[*]"; color="$CYAN" ;;
    esac

    printf '  %s%s %s%s\n' "$color" "$icon" "$msg" "$RESET"
}

Help() {
    cat <<EOF
${BOLD}linux-privesc-enum.sh v${VERSION}${RESET} — Linux Privilege Escalation Enumeration

Usage: ${0##*/} [arguments]

Arguments:
    user        User information (id, whoami, groups, users with a login shell)
    sys         System information (uname, os-release, issue, disk)
    net         Network information (hosts, ss -tulnp)
    ss          Search for SUID / SGID files across the whole filesystem (/)
    sudo        Check sudo -l -n (misconfiguration)
    cap         Check capabilities (getcap -r /)
    wperm       Root-owned files writable by current user
    path        Check PATH hijacking (writable directories in \$PATH)
    cron        Crontab and /etc/cron* files
    o           Other (bash history)
    all         Run all checks (default if no arguments given)
    help        Show this help

Examples:
    ${0##*/} user
    ${0##*/} ss
    ${0##*/} sudo cap wperm path
    ${0##*/} all
EOF
}

Users() {
    Banner "USER — User information"

    Show "whoami"               whoami
    Show "hostname"             hostname
    Show "id"                   id
    Show "groups"               groups
    Show "Users with a login shell (/etc/passwd)" LoginUsers
}

LoginUsers() {
    local shells_tmp
    shells_tmp=$(mktemp)

    if [[ -r /etc/shells ]]; then
        grep -vE '^#|^$' /etc/shells > "$shells_tmp"
    else
        printf '%s\n' /bin/sh /bin/bash /bin/dash /bin/zsh /bin/ksh /bin/csh /bin/tcsh > "$shells_tmp"
    fi

    awk -F: -v shellfile="$shells_tmp" '
        BEGIN {
            while ((getline line < shellfile) > 0) valid[line] = 1
        }
        valid[$7] { print }
    ' /etc/passwd

    rm -f "$shells_tmp"
}

System() {
    Banner "SYSTEM — System information"

    Show "uname -a"             uname -a
    Show "/etc/os-release"      cat /etc/os-release
    Show "/etc/issue"           cat /etc/issue
    Show "/proc/version"        cat /proc/version
    Show "Disk space (df -h)"   df -h
}

Network() {
    Banner "NETWORK — Network information"

    Show "/etc/hosts"                       cat /etc/hosts
    Show "Listening ports (ss -tulnp)"      ss -tulnp
}

SUGID() {
    Banner "SUID / SGID — /"

    Status info "Scanning / (this may take a while)..."

    local result
    result=$(find / -type f \( -perm -4000 -o -perm -2000 \) 2>/dev/null)

    if [[ -n "$result" ]]; then
        printf '%s\n' "$result" | sed 's/^/  /'
        printf '\n'
    else
        Status ok "No SUID/SGID files found"
    fi
    printf '\n'
}

SudoMisconfig() {
    Banner "SUDO — sudo -l -n"
 
    local result
    result=$(sudo -l -n 2>&1)
    local rc=$?
 
    if [[ $rc -ne 0 ]]; then
        Status info "sudo -l -n unavailable without a password, or sudo is not installed"
    fi
    printf '%s\n' "$result" | sed 's/^/  /'
    printf '\n'
}

Capabilities() {
    Banner "CAPABILITIES — getcap -r /"

    Status info "Scanning file capabilities..."

    local result
    result=$(getcap -r / 2>/dev/null)

    if [[ -n "$result" ]]; then
        printf '%s\n' "$result" | sed 's/^/  /'
        printf '\n'
        local count
        count=$(printf '%s\n' "$result" | wc -l)
        Status info "Files with capabilities found: $count"
    else
        Status info "No files with capabilities found (or getcap unavailable)"
    fi
    printf '\n'
}

WritablePerms() {
    Banner "FILE PERMISSIONS — Root-owned files writable by current user (excluding /proc, /sys)"

    Label "Root files WRITABLE by current user"
    local writable
    writable=$(find / \( -path /proc -o -path /sys \) -prune -o \
        -type f -user root -writable -print 2>/dev/null)
    if [[ -n "$writable" ]]; then
        printf '%s\n' "$writable" | sed 's/^/  /'
    else
        printf '  %s(none found)%s\n' "$DIM" "$RESET"
    fi
    printf '\n'

    if [[ -n "$writable" ]]; then
        Status info "Root-owned files writable by current user found"
    else
        Status info "No root-owned files writable by current user found"
    fi
    printf '\n'
}

PathHijack() {
    Banner "PATH CHECK — \$PATH"

    printf '  %sCurrent $PATH:%s\n  %s\n\n' "$GREEN" "$RESET" "$PATH"

    local IFS=':'
    local -a dirs=($PATH)
    local dir
    local -a bad=()

    for dir in "${dirs[@]}"; do
        if [[ -z "$dir" ]]; then
            bad+=("(empty entry in PATH)")
            continue
        fi
        if [[ "$dir" == "." ]]; then
            bad+=(". (current directory in PATH)")
            continue
        fi
        if [[ -d "$dir" && -w "$dir" ]]; then
            bad+=("$dir")
        fi
    done

    if [[ ${#bad[@]} -gt 0 ]]; then
        Status info "Writable directories found in PATH: ${#bad[@]}"
        printf '\n'
    else
        Status info "No writable directories found in PATH"
        printf '\n'
    fi

    Label "Permissions on PATH directories (ls -ld)"
    local d
    for d in "${dirs[@]}"; do
        [[ -n "$d" && -d "$d" ]] && ls -ld "$d" 2>/dev/null | sed 's/^/  /'
    done
    printf '\n'
}

Cron() {
    Banner "CRON — Scheduled tasks"

    if [[ -r /etc/crontab ]]; then
        Show "/etc/crontab" cat /etc/crontab
    else
        Status warn "No access to /etc/crontab"
        printf '\n'
    fi

    Show "Cron files (ls -la /etc/cron*)" bash -c 'ls -la /etc/cron* 2>/dev/null'
}

Other() {
    Banner "OTHER — Additional"

    if [[ -r "$HOME/.bash_history" ]]; then
        Show "Bash history (last 10 commands)" tail -n 10 "$HOME/.bash_history"
    else
        Status info "Bash history unavailable or unreadable"
        printf '\n'
    fi
}

Intro() {
    printf '%s%s\n' "$BOLD$MAGENTA" " ####   ####   #####  #   #  #####   ####   ####  "
    printf '%s\n' " #   #  #   #    #    #   #  #      #      #      "
    printf '%s\n' " ####   ####     #    #   #  ###     ###   #      "
    printf '%s\n' " #      #  #     #     # #   #          #  #      "
    printf '%s\n%s\n' " #      #   #  #####    #    #####  ####    ####  " "$RESET"
    printf '%s%s\n' "$BOLD$MAGENTA" "      #####  #   #  #   #  #   #  "
    printf '%s\n' "      #      ##  #  #   #  ## ##  "
    printf '%s\n' "      ###    # # #  #   #  # # #  "
    printf '%s\n' "      #      #  ##  #   #  #   #  "
    printf '%s\n%s\n' "      #####  #   #   ###   #   #  " "$RESET"
    printf '  %sLinux Privilege Escalation Enumeration — v%s%s\n' "$DIM" "$VERSION" "$RESET"
    printf '  %s%s@%s — %s%s\n\n' "$DIM" "$(whoami 2>/dev/null)" "$(hostname 2>/dev/null)" "$(date '+%Y-%m-%d %H:%M:%S')" "$RESET"
}

RunAll() {
    Intro
    Users
    System
    Network
    SUGID
    SudoMisconfig
    Capabilities
    WritablePerms
    PathHijack
    Cron
    Other
}

arguments() {
    local -a args=()
    local arg
    local -A seen=()

    for arg in "$@"; do
        if [[ "$arg" == "help" ]]; then
            Help
            return 0
        fi

        if [[ ${seen["$arg"]+exists} ]]; then
            continue
        fi

        seen["$arg"]=1
        args+=("$arg")
    done

    if [[ ${#args[@]} -eq 0 ]]; then
        RunAll
        return
    fi

    for arg in "${args[@]}"; do
        case "$arg" in
            user)   Users ;;
            sys)    System ;;
            net)    Network ;;
            ss)     SUGID ;;
            sudo)   SudoMisconfig ;;
            cap)    Capabilities ;;
            wperm)  WritablePerms ;;
            path)   PathHijack ;;
            cron)   Cron ;;
            o)      Other ;;
            all)    RunAll ;;
            *)      printf '[!] Unknown argument: %s\n' "'$arg', use 'help' to get a list of commands" >&2 ;;
        esac
    done
}

arguments "$@"
