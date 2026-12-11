# The README GIF: Hangar turns off the Lua language server and the StyLua
# formatter, and after a restart both stay off. Run it through record.lua,
# which supplies the output and the session that the hidden line enters.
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

# Beat 1: open a Lua file. Only the language server prints this text.
Type "nvim greet.lua"
Enter
Wait+Screen /Undefined global/
Sleep 1500ms

# Beat 2: open the view.
Type ':lua require("hangar").open()'
Enter
Wait+Screen /lua_ls\s+On\s+Running 1/
Sleep 1500ms

# Beat 3: turn off the language server.
Space
Wait+Screen /lua_ls\s+Off\s+Disabled/
Sleep 2s

# Beat 4: turn off the formatter.
Type "4"
Wait+Screen /stylua\s+On\s+Configured/
Sleep 1500ms
Space
Wait+Screen /stylua\s+Off\s+Disabled/
Sleep 2s

# Beat 5: close. The pattern matches only a line without a diagnostic after
# it; the open view covers the end of that line.
Type "q"
Sleep 400ms
Wait+Screen /(?m)prnt\(greet\("hangar"\)\)\s*$/
Sleep 1500ms
Type ":q"
Enter
Wait
Sleep 1s

# Beat 6: restart. A server that started would show its diagnostic within the
# sleep, so the wait for the clean line comes after it.
Type "nvim greet.lua"
Enter
Wait+Screen /local function greet/
Sleep 2s
Wait+Screen /(?m)prnt\(greet\("hangar"\)\)\s*$/
Type ':lua require("hangar").open()'
Enter
Wait+Screen /lua_ls\s+Off\s+Disabled/
Sleep 1500ms
Type "4"
Wait+Screen /stylua\s+Off\s+Disabled/
Sleep 3s
Type "q"
Sleep 400ms
Type ":q"
Enter
Wait

Hide
Type "exit"
Enter
Sleep 500ms
