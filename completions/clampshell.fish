function __clampshell_should_offer_completions_for_flags_or_options -a expected_commands
    set -l non_repeating_flags_or_options $argv[2..]
    set -l non_repeating_flags_or_options_absent 0
    set -l positional_index 0
    set -l commands
    __clampshell_parse_tokens
    test "$commands" = "$expected_commands"; and return $non_repeating_flags_or_options_absent
end

function __clampshell_should_offer_completions_for_positional -a expected_commands positional_index_comparison expected_positional_index
    set -l non_repeating_flags_or_options
    set -l non_repeating_flags_or_options_absent 0
    set -l positional_index 0
    set -l commands
    __clampshell_parse_tokens
    test "$commands" = "$expected_commands" -a \( "$positional_index" "$positional_index_comparison" "$expected_positional_index" \)
end

function __clampshell_parse_tokens -S
    set -l unparsed_tokens (__clampshell_tokens -pc)
    switch $unparsed_tokens[1]
    case 'clampshell'
        __clampshell_parse_subcommand 0 'version' 'h/help'
        switch $unparsed_tokens[1]
        case 'status'
            __clampshell_parse_subcommand 0 'a/all' 'd/display=' 'version' 'h/help'
        case 'apply'
            __clampshell_parse_subcommand 0 'dry-run' 'd/display=' 'config=' 'what-if=' 'version' 'h/help'
        case 'watch'
            __clampshell_parse_subcommand 0 'config=' 'interval=' 'settle=' 'verbose' 'version' 'h/help'
        case 'config'
            __clampshell_parse_subcommand 0 'version' 'h/help'
            switch $unparsed_tokens[1]
            case 'path'
                __clampshell_parse_subcommand 0 'version' 'h/help'
            case 'example'
                __clampshell_parse_subcommand 0 'version' 'h/help'
            case 'check'
                __clampshell_parse_subcommand 0 'config=' 'version' 'h/help'
            end
        case 'help'
            __clampshell_parse_subcommand -r 1 'version'
        end
    end
end

function __clampshell_tokens
    if test (string split -m 1 -f 1 -- . "$FISH_VERSION") -gt 3
        commandline --tokens-raw $argv
    else
        commandline -o $argv
    end
end

function __clampshell_parse_subcommand -S -a positional_count
    argparse -s r -- $argv
    set -l option_specs $argv[2..]
    set -l is_repeating_positional $_flag_r
    set -el _flag_r
    set -a commands $unparsed_tokens[1]
    set positional_index 0
    while true
        set -e unparsed_tokens[1]
        argparse -sn "$commands" $option_specs -- $unparsed_tokens 2> /dev/null
        set unparsed_tokens $argv
        set positional_index (math $positional_index + 1)
        for non_repeating_flag_or_option in $non_repeating_flags_or_options
            if set -ql "_flag_$(string replace -a - _ -- $non_repeating_flag_or_option)"
                set non_repeating_flags_or_options_absent 1
                break
            end
        end
        test (count $unparsed_tokens) -eq 0 -o \( -z "$is_repeating_positional" -a "$positional_index" -gt "$positional_count" \) && break
    end
end

function __clampshell_complete_directories
    set -l token (commandline -t)
    string match -- '*/' $token
    set -l subdirs $token*/
    printf %s\n $subdirs
end

function __clampshell_custom_completion
    set -x SAP_SHELL fish
    set -x SAP_SHELL_VERSION $FISH_VERSION
    set -l tokens (__clampshell_tokens -p)
    if test -z "$(__clampshell_tokens -t)"
        set -l index (count (__clampshell_tokens -pc))
        set tokens $tokens[..$index] \'\' $tokens[(math $index + 1)..]
    end
    command $tokens[1] $argv $tokens
end

complete -c 'clampshell' -f
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell" version' -l 'version' -d 'Show the version.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell" h help' -s 'h' -l 'help' -d 'Show help information.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_positional "clampshell" -eq 1' -fa 'status' -d 'Show each external display\'s live mode, as the hardware and as macOS report it (read-only).'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_positional "clampshell" -eq 1' -fa 'apply' -d 'Bring displays back within their rules: refresh rate first, then colour mode.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_positional "clampshell" -eq 1' -fa 'watch' -d 'Keep displays within their rules: re-check after reconnects, lid close, wake, and on a timer.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_positional "clampshell" -eq 1' -fa 'config' -d 'Show where the rules file lives, an example, or check a rules file.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_positional "clampshell" -eq 1' -fa 'help' -d 'Show subcommand help information.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell status" a all' -l 'all' -s 'a' -d 'Also list every timing the display offers.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell status" d display' -l 'display' -s 'd' -d 'Only show displays whose name contains this text.' -rfka ''
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell status" version' -l 'version' -d 'Show the version.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell status" h help' -s 'h' -l 'help' -d 'Show help information.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell apply" dry-run' -l 'dry-run' -d 'Show what would change and why, without changing anything.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell apply" d display' -l 'display' -s 'd' -d 'Only consider displays whose name contains this text.' -rfka ''
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell apply" config' -l 'config' -d 'Path to the rules file (default: ~/.config/clampshell/config.json).' -rfka ''
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell apply" what-if' -l 'what-if' -d 'Plan as if the display were in another mode, given as <bits>@<hz>, for example 12@120 or 10@144.' -rfka ''
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell apply" version' -l 'version' -d 'Show the version.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell apply" h help' -s 'h' -l 'help' -d 'Show help information.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell watch" config' -l 'config' -d 'Path to the rules file (default: ~/.config/clampshell/config.json).' -rfka ''
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell watch" interval' -l 'interval' -d 'Seconds between periodic checks.' -rfka ''
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell watch" settle' -l 'settle' -d 'Seconds to wait after a display change before checking.' -rfka ''
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell watch" verbose' -l 'verbose' -d 'Log every display event and every reading.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell watch" version' -l 'version' -d 'Show the version.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell watch" h help' -s 'h' -l 'help' -d 'Show help information.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell config" version' -l 'version' -d 'Show the version.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell config" h help' -s 'h' -l 'help' -d 'Show help information.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_positional "clampshell config" -eq 1' -fa 'path' -d 'Print the default rules file path.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_positional "clampshell config" -eq 1' -fa 'example' -d 'Print an example rules file.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_positional "clampshell config" -eq 1' -fa 'check' -d 'Validate a rules file and show which displays each rule matches.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell config path" version' -l 'version' -d 'Show the version.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell config path" h help' -s 'h' -l 'help' -d 'Show help information.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell config example" version' -l 'version' -d 'Show the version.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell config example" h help' -s 'h' -l 'help' -d 'Show help information.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell config check" config' -l 'config' -d 'Path to the rules file (default: ~/.config/clampshell/config.json).' -rfka ''
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell config check" version' -l 'version' -d 'Show the version.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell config check" h help' -s 'h' -l 'help' -d 'Show help information.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell help" version' -l 'version' -d 'Show the version.'
