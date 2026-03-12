#!/usr/bin/env bash
# Shared helpers for the m1s-build-recipes build-*.sh scripts.
# Sourced, not executed. Expects RECIPES_DIR to be set by the caller, then
# sources params.conf and exposes resolve_src / need_tool / apply_patch_once.

: "${RECIPES_DIR:?_common.sh: RECIPES_DIR must be set before sourcing}"
# shellcheck source=params.conf
source "$RECIPES_DIR/params.conf"

OUT_BASE="${OUT_BASE:-$RECIPES_DIR/out}"

need_tool() {
    command -v "$1" >/dev/null 2>&1 || {
        echo "ERROR: required tool '$1' not found in PATH" >&2
        exit 1
    }
}

# resolve_src ENVVAR DIRNAME REPO_URL [COMMIT] [BRANCH] [recursive]
#   1. honour $ENVVAR if set                          (explicit override)
#   2. else use the sibling checkout ../DIRNAME       (this project's trees)
#   3. else clone REPO_URL@COMMIT into ./work/DIRNAME (clean machine)
# Echoes an absolute path; all git chatter goes to stderr.
resolve_src() {
    local envname="$1" dir="$2" repo="$3" commit="${4:-}" branch="${5:-}" recursive="${6:-}"
    local override="${!envname:-}"
    if [[ -n "$override" ]]; then realpath "$override"; return; fi

    local sibling="$RECIPES_DIR/../$dir"
    if [[ -d "$sibling/.git" ]]; then realpath "$sibling"; return; fi

    local work="$RECIPES_DIR/work/$dir"
    if [[ ! -d "$work/.git" ]]; then
        echo "==> Cloning $repo -> work/$dir" >&2
        git clone ${branch:+--branch "$branch"} ${recursive:+--recursive} "$repo" "$work" >&2
        [[ -n "$commit" ]] && git -C "$work" checkout --detach "$commit" >&2
        [[ "$recursive" == "recursive" ]] && git -C "$work" submodule update --init --recursive >&2
    fi
    realpath "$work"
}

# apply_patch_once PATCHFILE SRCDIR
#   Applies a patch to a git tree, idempotently: if it already applies in
#   reverse (i.e. is already present), it's skipped. Works on the project's
#   pre-patched sibling trees and on fresh clones alike.
apply_patch_once() {
    local patch="$1" src="$2"
    [[ -f "$patch" ]] || { echo "ERROR: patch not found: $patch" >&2; exit 1; }
    if git -C "$src" apply --reverse --check "$patch" 2>/dev/null; then
        echo "    patch already applied: $(basename "$patch")"
    else
        echo "    applying: $(basename "$patch")"
        git -C "$src" apply "$patch"
    fi
}
