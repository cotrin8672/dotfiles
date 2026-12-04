# From the repo root: nu --env-config dot_config/nushell/env.nu --config dot_config/nushell/config.nu tests/nushell_cd.nu
use std/assert

assert equal (scope aliases | where name == cd | get 0.expansion) 'cd-with-zoxide'
let completion = ('cd dot_confi' | commandline complete --detailed | first)
assert equal $completion.span {start: 3, end: 12} 'Tab must replace the path, not insert before cd'
assert equal $completion.kind 'directory'

let target = ('dot_config' | path expand)
assert equal (do { cd dot_config; pwd }) $target
if $nu.os-info.name == 'windows' {
    # Exercise UNC-prefix handling without depending on a network share.
    let extended = '\\?\' + $target
    assert equal (do { cd $extended; pwd }) $target
    assert equal (do { cd ('\' + $extended); pwd }) $target
}
