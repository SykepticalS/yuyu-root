package com.sykepticals.injector.root

import java.io.File

/** Fixed operations only. Every interpolated path is a quoted argument. */
object RootScripts {
    private fun q(value: String) = PathPolicy.quote(value)

    private val header = """
        #!/system/bin/sh
        set -eu
        PATH=/system/bin:/system/xbin
        export PATH
        umask 077
        fail() { echo "${'$'}*" >&2; return 1; }
        # Examine every component under a trusted Android storage/package root.
        check_chain() {
            check_path=${'$'}1
            check_rest=${'$'}2
            [ ! -L "${'$'}check_path" ] || { fail "Symbolic link root"; return 1; }
            [ -d "${'$'}check_path" ] || { fail "Storage root is unavailable"; return 1; }
            while [ -n "${'$'}check_rest" ]; do
                check_part=${'$'}{check_rest%%/*}
                if [ "${'$'}check_rest" = "${'$'}check_part" ]; then
                    check_rest=
                else
                    check_rest=${'$'}{check_rest#*/}
                fi
                check_path="${'$'}check_path/${'$'}check_part"
                [ ! -L "${'$'}check_path" ] || { fail "Symbolic links are forbidden"; return 1; }
                if [ -n "${'$'}check_rest" ] && [ -e "${'$'}check_path" ]; then
                    [ -d "${'$'}check_path" ] || { fail "Non-directory path component"; return 1; }
                fi
            done
        }
        regular_or_absent() {
            [ ! -L "${'$'}1" ] || { fail "Symbolic links are forbidden"; return 1; }
            if [ -e "${'$'}1" ]; then
                [ -f "${'$'}1" ] || { fail "Only regular files are allowed"; return 1; }
            fi
        }
    """.trimIndent() + "\n"

    fun install(
        externalRoot: File,
        assetRelative: String,
        gameUid: Int,
        transaction: File,
        files: List<String>,
        nonce: String
    ): String {
        PathPolicy.relative(assetRelative)
        files.forEach { PathPolicy.relative(it) }
        require(gameUid > 0 && nonce.matches(Regex("[a-zA-Z0-9-]+")))
        val assets = File(externalRoot, assetRelative)
        return buildString {
            append(header)
            append("base=${q(externalRoot.absolutePath)}\n")
            append("asset_rel=${q(assetRelative)}\n")
            append("assets=${q(assets.absolutePath)}\n")
            append("work=${q(transaction.absolutePath)}\n")
            append("game_uid=$gameUid\n")
            append("nonce=${q(nonce)}\n")
            append("""
                guard_asset() {
                    check_chain "${'$'}base" "${'$'}asset_rel/${'$'}1" || return 1
                    regular_or_absent "${'$'}assets/${'$'}1" || return 1
                }
                ensure_parents() {
                    parent_path=${'$'}assets
                    parent_rest=${'$'}{1%/*}
                    [ "${'$'}parent_rest" != "${'$'}1" ] || return 0
                    while [ -n "${'$'}parent_rest" ]; do
                        parent_part=${'$'}{parent_rest%%/*}
                        if [ "${'$'}parent_rest" = "${'$'}parent_part" ]; then parent_rest=; else parent_rest=${'$'}{parent_rest#*/}; fi
                        parent_path="${'$'}parent_path/${'$'}parent_part"
                        [ ! -L "${'$'}parent_path" ] || return 1
                        if [ ! -e "${'$'}parent_path" ]; then
                            mkdir -m 0755 "${'$'}parent_path" || return 1
                            chown "${'$'}game_uid:${'$'}game_uid" "${'$'}parent_path" || return 1
                        fi
                        [ -d "${'$'}parent_path" ] || return 1
                    done
                }
                preflight() {
                    guard_asset "${'$'}1" || return 1
                    pre_target="${'$'}assets/${'$'}1"
                    pre_temp="${'$'}{pre_target%/*}/.sykepticals-${'$'}nonce-${'$'}2"
                    [ ! -e "${'$'}pre_temp" ] && [ ! -L "${'$'}pre_temp" ] || { fail "Temporary path already exists"; return 1; }
                    check_chain "${'$'}work/new" "${'$'}1" || return 1
                    [ -f "${'$'}work/new/${'$'}1" ] || return 1
                }
                install_one() {
                    install_rel=${'$'}1
                    install_id=${'$'}2
                    guard_asset "${'$'}install_rel" || return 1
                    install_target="${'$'}assets/${'$'}install_rel"
                    install_temp="${'$'}{install_target%/*}/.sykepticals-${'$'}nonce-${'$'}install_id"
                    if [ -f "${'$'}install_target" ]; then
                        cp -p "${'$'}install_target" "${'$'}work/backup/${'$'}install_id" || return 1
                    fi
                    : > "${'$'}work/started/${'$'}install_id" || return 1
                    ensure_parents "${'$'}install_rel" || return 1
                    guard_asset "${'$'}install_rel" || return 1
                    (set -C; : > "${'$'}install_temp") || return 1
                    if [ -f "${'$'}install_target" ]; then
                        cp -p "${'$'}install_target" "${'$'}install_temp" || return 1
                    else
                        chown "${'$'}game_uid:${'$'}game_uid" "${'$'}install_temp" || return 1
                        chmod 0644 "${'$'}install_temp" || return 1
                    fi
                    cat "${'$'}work/new/${'$'}install_rel" > "${'$'}install_temp" || return 1
                    guard_asset "${'$'}install_rel" || return 1
                    mv -f "${'$'}install_temp" "${'$'}install_target" || return 1
                }
                rollback_one() {
                    rollback_rel=${'$'}1
                    rollback_id=${'$'}2
                    [ -f "${'$'}work/started/${'$'}rollback_id" ] || return 0
                    guard_asset "${'$'}rollback_rel" || return 1
                    rollback_target="${'$'}assets/${'$'}rollback_rel"
                    rollback_temp="${'$'}{rollback_target%/*}/.sykepticals-${'$'}nonce-${'$'}rollback_id"
                    regular_or_absent "${'$'}rollback_temp" || return 1
                    rm -f "${'$'}rollback_temp" || return 1
                    if [ -f "${'$'}work/backup/${'$'}rollback_id" ]; then
                        cp -p "${'$'}work/backup/${'$'}rollback_id" "${'$'}rollback_temp" || return 1
                        mv -f "${'$'}rollback_temp" "${'$'}rollback_target" || return 1
                    else
                        rm -f "${'$'}rollback_target" || return 1
                    fi
                }
                rollback() {
                    trap - EXIT INT TERM
                    set +e
                    rollback_failed=0
            """.trimIndent())
            append('\n')
            files.withIndex().reversed().forEach { (index, path) ->
                append("rollback_one ${q(path)} $index || rollback_failed=1\n")
            }
            append("""
                    if [ "${'$'}rollback_failed" -eq 0 ]; then
                        : > "${'$'}work/rollback-complete"
                    else
                        echo "Rollback incomplete; recovery files were retained" >&2
                    fi
                }
                trap 'exit_status=${'$'}?; rollback; exit "${'$'}exit_status"' EXIT
                trap 'exit 130' INT
                trap 'exit 143' TERM
                check_chain "${'$'}base" "${'$'}asset_rel"
                [ -d "${'$'}assets" ] || { fail "Game assets are missing; open the game once first"; exit 1; }
            """.trimIndent())
            append('\n')
            files.forEachIndexed { index, path -> append("preflight ${q(path)} $index\n") }
            files.forEachIndexed { index, path -> append("install_one ${q(path)} $index\n") }
            append(": > \"\${work}/complete\"\n")
            append("trap - EXIT INT TERM\n")
        }
    }

    /** Exact files only; validation is repeated just before unlinking. */
    fun deleteFiles(base: File, relativePaths: List<String>): String = buildString {
        relativePaths.forEach { PathPolicy.relative(it) }
        append(header)
        relativePaths.forEach { path ->
            append("check_chain ${q(base.absolutePath)} ${q(path)}\n")
            append("regular_or_absent ${q(File(base, path).absolutePath)}\n")
        }
        relativePaths.forEach { path ->
            append("check_chain ${q(base.absolutePath)} ${q(path)}\n")
            append("regular_or_absent ${q(File(base, path).absolutePath)}\n")
            append("rm -f ${q(File(base, path).absolutePath)}\n")
        }
    }
}
