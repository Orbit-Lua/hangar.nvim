# The tools GIF: Hangar turns off a linter and a Tree-sitter parser. The
# warning goes away at once, and the colors then come from the syntax file. Run it
# through record.lua, which supplies the output and the session that the hidden
# line enters.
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

# Beat 1: open a Lua file. Only Luacheck prints this text.
Type "nvim greet.lua"
Enter
Wait+Screen /undefined variable/
Sleep 1500ms

# Beat 2: turn off the linter.
Type ':lua require("hangar").open()'
Enter
Wait+Screen /1 LSP/
Sleep 800ms
Type "3"
Wait+Screen /luacheck\s+On/
Sleep 1500ms
Space
Wait+Screen /luacheck\s+Off\s+Disabled/
Sleep 2s

# Beat 3: turn off the parser.
Type "5"
Wait+Screen /lua\s+On/
Sleep 1500ms
Space
Wait+Screen /lua\s+Off\s+Disabled/
Sleep 2s

# Beat 4: close the view. The pattern matches only a line without a warning.
Type "q"
Sleep 400ms
Wait+Screen /(?m)prnt\(greet\("hangar"\)\)\s*$/
Sleep 3s

Hide
Type ":qa!"
Enter
Wait
Type "exit"
Enter
Sleep 500ms
