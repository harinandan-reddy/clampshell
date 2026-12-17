#!/usr/bin/env python3
"""Generate a PowerShell completer from `clampshell --experimental-dump-help`.

swift-argument-parser generates zsh, bash and fish completions itself but not
PowerShell, so this script builds one from the same command tree.
"""
import json
import sys


def words(command):
    out = []
    for arg in command.get("arguments", []):
        if arg.get("kind") == "positional":
            continue
        for name in arg.get("names", []):
            prefix = "--" if name.get("kind") in ("long", "longWithSingleDash") else "-"
            out.append(prefix + name["name"])
    return out


def walk(command, path, table):
    subs = [s["commandName"] for s in command.get("subcommands", [])]
    table[" ".join(path)] = subs + words(command) + ["--help"]
    for sub in command.get("subcommands", []):
        walk(sub, path + [sub["commandName"]], table)


tree = json.load(sys.stdin)["command"]
table = {}
walk(tree, [], table)
entries = "\n".join(
    "        '{}' = @({})".format(k, ", ".join("'{}'".format(w) for w in sorted(set(v))))
    for k, v in table.items()
)
print(f"""# PowerShell completion for clampshell (generated; do not edit)
Register-ArgumentCompleter -Native -CommandName clampshell -ScriptBlock {{
    param($wordToComplete, $commandAst, $cursorPosition)
    $tree = @{{
{entries}
    }}
    $path = @()
    foreach ($element in ($commandAst.CommandElements | Select-Object -Skip 1)) {{
        $text = $element.ToString()
        if ($text -eq $wordToComplete) {{ break }}
        $candidate = (@($path) + $text) -join ' '
        if ($tree.ContainsKey($candidate)) {{ $path += $text }}
    }}
    $tree[(@($path) -join ' ')] | Where-Object {{ $_ -like "$wordToComplete*" }} | ForEach-Object {{
        [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
    }}
}}""")
