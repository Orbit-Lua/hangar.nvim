# The install GIF: Hangar installs a missing formatter with Mason, and conform
# then formats the buffer with it. Run it through record.lua, which supplies the
# output and the session that the hidden line enters.
# Each Wait+Screen names text that only its beat shows. A beat that fails ends
# the tape with an error, and the recorder publishes nothing.

Set Shell bash
Set FontSize 15
Set LetterSpacing 0
Set FontFamily "FiraCode Nerd Font"
Set Width 1280
Set Height 720
Set Padding 24
Set Theme "TokyoNight"
Set TypingSpeed 60ms
Set WaitPattern /^\$\s*$/
Set WaitTimeout 30s

Hide
Type 'source "$HANGAR_DEMO_ENTER"'
Enter
Wait
Type "clear"
Enter
Wait
Show

# Beat 1: open a file without a format.
Type "nvim greet.lua"
Enter
Wait+Screen /local function greet\( name/
Sleep 1500ms

# Beat 2: the formatter is missing.
Type ':lua require("hangar").open()'
Enter
Wait+Screen /1 LSP/
Sleep 800ms
Type "4"
Wait+Screen /stylua\s+On\s+Not installed/
Sleep 2s

# Beat 3: install it.
Type "i"
Wait+Screen@60s /stylua\s+On\s+Configured/
Sleep 2500ms

# Beat 4: format and save the buffer.
Type "q"
Sleep 400ms
Type ':lua require("conform").format()'
Enter
Wait+Screen /local function greet\(name, greeting\)/
Sleep 800ms
Type ":write"
Enter
Sleep 3s

Hide
Type ":qa!"
Enter
Wait
Type "exit"
Enter
Sleep 500ms
