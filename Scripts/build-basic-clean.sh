#!/bin/bash
set -euo pipefail
cd "$1"

# Only reuse the reviewed Mole 1.76.0 cache/log paths. Re-audit both
# functions before upgrading. Never silently substitute a full cleanup.
shasum -a 256 -c - <<'HASHES'
f5343bb5241ffd49e06dcee40a6ba9c3578a615a4c0033047de0bb7d3a4c76fc  bin/clean.sh
f4fd1f7e76e66612932d9bf602527ed8ccacf3cb00040f99e6bc723665dcceee  lib/clean/user.sh
HASHES

# Retain Mole's whitelist, process guards, dry-run ledger and final checks.
# Stop user essentials before Trash, recent items and Mail. Replace the
# section dispatcher entirely so no prefetch or other sections can run.
{
    # Basic mode never requests or adopts an admin session.
    sed '/^    run_clean_sections() {/,$d' bin/clean.sh |
        sed '/^    echo -e ".*Clean Your Mac.*"/,/^}$/c\
    SYSTEM_CLEAN=false\
}
' |
        sed '/^        check_tcc_permissions$/d; /^        start_legacy_analyzer_cache_sweep$/c\
        :
'
    sed -n '/^clean_user_essentials() {$/,/^    _clean_user_log_directory /p' lib/clean/user.sh
    cat <<'BODY'
}
    run_clean_sections() {
        start_section "User caches and logs"
        _run_cleanup_step --required clean_user_essentials || return $?
        end_section
    }
BODY
    sed -n '/^    run_clean_sections || cleanup_cancel_rc=/,$p' bin/clean.sh
} > bin/basic-clean.sh
/bin/bash -n bin/basic-clean.sh
