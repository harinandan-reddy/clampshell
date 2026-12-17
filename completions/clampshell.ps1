# PowerShell completion for clampshell (generated; do not edit)
Register-ArgumentCompleter -Native -CommandName clampshell -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)
    $tree = @{
        '' = @('--help', '--version', '-h', 'apply', 'config', 'help', 'selftest-switch', 'status', 'watch')
        'status' = @('--all', '--display', '--help', '--version', '-a', '-d', '-h')
        'apply' = @('--config', '--display', '--dry-run', '--help', '--version', '--what-if', '-d', '-h')
        'watch' = @('--config', '--help', '--interval', '--settle', '--verbose', '--version', '-h')
        'config' = @('--help', '--version', '-h', 'check', 'example', 'path')
        'config path' = @('--help', '--version', '-h')
        'config example' = @('--help', '--version', '-h')
        'config check' = @('--config', '--help', '--version', '-h')
        'selftest-switch' = @('--display', '--help', '--version', '--yes', '-d', '-h')
        'help' = @('--help', '--version', '-h')
    }
    $path = @()
    foreach ($element in ($commandAst.CommandElements | Select-Object -Skip 1)) {
        $text = $element.ToString()
        if ($text -eq $wordToComplete) { break }
        $candidate = (@($path) + $text) -join ' '
        if ($tree.ContainsKey($candidate)) { $path += $text }
    }
    $tree[(@($path) -join ' ')] | Where-Object { $_ -like "$wordToComplete*" } | ForEach-Object {
        [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
    }
}
