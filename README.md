# linux-privesc-enum

Bash-based Linux enumeration tool for security assessments, CTFs, and privilege escalation research.

## Overview

`linux-privesc-enum` is a Bash script designed to collect useful information from a Linux system during the enumeration phase of a security assessment. The script gathers information about users, the operating system, kernel, disk space, network configuration, SUID/SGID binaries, sudo permissions, file capabilities, writable files/directories, cron jobs, and shell history.

The script supports running individual checks or all checks at once, and uses colored/formatted output when running in an interactive terminal.

## Features

### Users
* Current user (`whoami`)
* Hostname 
* User and group IDs (`id`)
* User groups (`groups`)
* Local users with a login shell from `/etc/passwd`

### System
* Kernel information (`uname -a`)
* Operating system information (`/etc/os-release`, `/etc/issue`)
* `/proc/version`
* Disk usage (`df -h`)

### Network
* `/etc/hosts`
* Listening ports (`ss -tulnp`)

### Permissions & Access
* SUID and SGID files across the filesystem
* `sudo -l -n` output (sudo configuration, no password check)
* File capabilities (`getcap -r /`)
* Root-owned files writable by the current user (excluding `/proc`, `/sys`)
* `$PATH` check - directories in `$PATH` writable by the current user, plus permissions of each `$PATH` directory

### Cron
* `/etc/crontab`
* Cron files under `/etc/cron*`

### Other
* Last 10 entries from Bash history

## Installation

Clone the repository:

```bash
git clone https://github.com/Nexus0xFault/linux-privesc-enum.git
cd linux-privesc-enum
```

Make the script executable:

```bash
chmod +x linux-privesc-enum.sh
```

## Usage

Run all checks (default):

```bash
./linux-privesc-enum.sh
```

Run one or more specific checks:

```bash
./linux-privesc-enum.sh <arguments>
```

### Available arguments

| Argument | Description                                                     |
|----------|------------------------------------------------------------------|
| `user`   | User information (id, whoami, groups, users with a login shell) |
| `sys`    | System information (uname, os-release, issue, disk)             |
| `net`    | Network information (hosts, `ss -tulnp`)                        |
| `ss`     | Search for SUID/SGID files across the whole filesystem (`/`)    |
| `sudo`   | Check `sudo -l -n`                                               |
| `cap`    | Check file capabilities (`getcap -r /`)                         |
| `wperm`  | Root-owned files writable by current user                       |
| `path`   | Check `$PATH` (writable directories in `$PATH`)                 |
| `cron`   | Crontab and `/etc/cron*` files                                  |
| `o`      | Other (Bash history)                                             |
| `all`    | Run all checks (default if no arguments given)                  |
| `help`   | Show help message                                                |

### Examples

```bash
./linux-privesc-enum.sh user
./linux-privesc-enum.sh ss
./linux-privesc-enum.sh sudo cap wperm path
./linux-privesc-enum.sh all
```

## Example output

The script organizes the collected information into several banner-separated sections:

```
┌──────────────────────────────────────────────────┐
│  USER — User information
└──────────────────────────────────────────────────┘

▸ whoami
  ...

▸ hostname
  ...

▸ id
  ...

┌──────────────────────────────────────────────────┐
│  SYSTEM — System information
└──────────────────────────────────────────────────┘

▸ uname -a
  ...

▸ /etc/os-release
  ...

etc...
```

## Disclaimer

This project is intended for educational purposes, CTFs, authorized security assessments, and laboratory environments. Do not use this tool against systems without proper authorization.

## License

MIT
