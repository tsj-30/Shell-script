#!/bin/bash

# Usage: ./split_build_logs.sh master_log_file.log

if [ -z "$1" ]; then
    echo "Usage: $0 <large_log_file>"
    exit 1
fi

log_filename=$(basename "$1")
log_root="${log_filename%.log}"

awk -v log_root="$log_root" '
BEGIN {
    package = "unknown"
    version = "unknown"
    pyversion = "unknown"
    out = ""
    outdir = "."
    in_block = 0
    header = ""
}

# Detect the start of a build info block
/Correct package_dirpath is/ {
    split($4, path_parts, "/")
    package = path_parts[2]
}

# Detect version export
/export VERSION=/ {
    split($2, ver_parts, "=")
    version = ver_parts[2]
}

# Start a new block at build-info marker.
/^bash read_buildinfo\.sh/ {
    if (out != "") close(out)
    out = ""
    in_block = 1
    package = "unknown"
    version = "unknown"
    pyversion = "unknown"
    header = $0 ORS
    next
}

{
    if (!in_block) next

    if (out == "") {
        header = header $0 ORS

        if ($0 ~ /SHA successfully generated for/ && match($0, /python_[0-9]+\.[0-9]+/)) {
            pyversion = substr($0, RSTART+7, RLENGTH-7)
            outdir = log_root "/" package
            system("mkdir -p \"" outdir "\"")
            out = outdir "/" package "-" version "-py" pyversion ".log"
            print "[INFO] Splitting log into: " out
            printf "%s", header > out
            header = ""
        }
        next
    }

    print $0 > out
}

END {
    if (out != "") close(out)
}
' "$1"

echo "Log splitting complete."
