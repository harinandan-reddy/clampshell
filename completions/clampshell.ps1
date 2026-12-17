# PowerShell completion for clampshell (generated; do not edit)
Register-ArgumentCompleter -Native -CommandName clampshell -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)
    $tree = @{
        '' = @('--help', '--version', '-h', 'help', 'status')
        'status' = @('--all', '--display', '--help', '--version', '-a', '-d', '-h')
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
