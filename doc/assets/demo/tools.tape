# The tools GIF: Hangar turns off a linter and a Tree-sitter parser. After a
# restart, the buffer has no warning, and its colors come from the syntax file. Run it through record.lua, which
# supplies the output and the session that the hidden line enters.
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

# Beat 4: restart. A linter that ran would show its warning within the sleep, so
# the wait for the clean line comes after it.
Type "q"
Sleep 1500ms
Type ":q"
Enter
Wait
Type "nvim greet.lua"
Enter
Wait+Screen /local function greet/
Sleep 2s
Wait+Screen /(?m)prnt\(greet\("hangar"\)\)\s*$/
Sleep 2s

Hide
Type ":qa!"
Enter
Wait
Type "exit"
Enter
Sleep 500ms
