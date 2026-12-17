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
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_positional "clampshell" -eq 1' -fa 'status' -d 'Show each external display\'s live mode and the colour modes its timing allows (read-only).'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_positional "clampshell" -eq 1' -fa 'help' -d 'Show subcommand help information.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell status" a all' -l 'all' -s 'a' -d 'Also list every timing the display offers.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell status" d display' -l 'display' -s 'd' -d 'Only show displays whose name contains this text.' -rfka ''
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell status" version' -l 'version' -d 'Show the version.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell status" h help' -s 'h' -l 'help' -d 'Show help information.'
complete -c 'clampshell' -n '__clampshell_should_offer_completions_for_flags_or_options "clampshell help" version' -l 'version' -d 'Show the version.'
