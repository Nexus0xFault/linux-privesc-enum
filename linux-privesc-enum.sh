#!/usr/bin/env bash

if [[ -t 1 && ${TERM:-dumb} != dumb ]]; then
    RED=$'\e[31m'
    GREEN=$'\e[32m'
    RESET=$'\e[0m'
else
    RED=''
    GREEN=''
    RESET=''
fi

Banner() {
    local title=$1

    printf '%s\n' "#############################################"
    printf '| %s\n' "$title"
    printf '%s\n\n' "#############################################"
}

Show() {
    local label=$1
    shift

    printf '%s%s:%s\n' "$RED" "$label" "$RESET"

    if ! "$@"; then
        printf '[!] Failed to execute: %s\n' "$label" >&2
    fi

    printf '\n'
}

Help() {
    cat <<EOF
Usage: ${0##*/} [arguments]

Arguments:
    user        Show user information
    ss          Search SUID / SGID files
    ss=PATH     Search SUID / SGID files in PATH
    s           Show system information
    n           Show network information
    o           Show other information
    help        Show this help message

Examples:
    ${0##*/} user
    ${0##*/} ss
    ${0##*/} ss=/usr/local
    ${0##*/} user s n
EOF
}

Users() {
    Banner "Users"

    Show "whoami"    whoami
    Show "hostname"  hostname
    Show "id"        id
    Show "groups"    groups
    Show "passwd"    cat /etc/passwd
}

SUGID() {
    local path=${1:-/}

    Banner "SUID / SGID"

    if [[ ! -d "$path" ]]; then
        printf '[!] Invalid directory: %s\n' "$path" >&2
        return 1
    fi

    printf '%sPath: %s%s\n\n' "$GREEN" "$path" "$RESET"

    Show "SUID files" find "$path" -type f -perm -4000 2>/dev/null
    Show "SGID files" find "$path" -type f -perm -2000 2>/dev/null
}

System() {
    Banner "System"

    Show "uname"            uname -a
    Show "os-release"       cat /etc/os-release
    Show "version system"   cat /proc/version
    Show "disk space"       df -h
}

Network() {
    Banner "Network"

    Show "hosts"  cat /etc/hosts
    Show "ss"     ss -tulnp
}

Other() {
    Banner "Other"

    if [[ -r /etc/crontab ]]; then
        Show "crontab (last 10)" tail -n 10 /etc/crontab
    else
        printf '[!] Cannot read /etc/crontab\n'
    fi

    if [[ -r "$HOME/.bash_history" ]]; then
        Show "history (last 10)" tail -n 10 "$HOME/.bash_history"
    else
        printf '[!] Bash history unavailable or unreadable\n'
    fi
}

arguments() {
    local -a args=()
    local arg
    local path
    local seen_arg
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
        Users
        SUGID /
        System
        Network
        Other
        return
    fi

    for arg in "${args[@]}"; do
        case "$arg" in
            user)
                Users
                ;;

            ss)
                SUGID /
                ;;

            ss=*)
                path="${arg#*=}"

                if [[ -z "$path" ]]; then
                    printf '[!] Path cannot be empty\n' >&2
                    continue
                fi

                SUGID "$path"
                ;;

            s)
                System
                ;;

            n)
                Network
                ;;

            o)
                Other
                ;;

            *)
                printf '[!] Unknown argument: %s\n' "$arg" >&2
                ;;
        esac
    done
}

arguments "$@"