# Record the demo

[record.lua](record.lua) records `doc/assets/demo.gif` in a disposable session.
The session cannot read your Neovim configuration, your data or your home directory.

| Asset | Tape | Story |
| --- | --- | --- |
| `doc/assets/demo.gif` | [demo.tape](demo.tape) | Hangar turns off the Lua language server and the StyLua formatter. After a restart of Neovim, both stay off. |

## Record

The host needs Linux with user namespaces, Nix and Git.
It also needs Bash, `script` and `unshare` from util-linux, and `fc-match` from fontconfig.
One nixpkgs revision pins [VHS](https://github.com/charmbracelet/vhs), ffmpeg, Neovim, the Lua language server, StyLua and the font.

1. Commit the recorder, the tape and the fixture. Push the commit to `main`.
2. Run the recorder from the repository root:

   ```sh
   nix shell github:NixOS/nixpkgs/9166c1c574e359658c018c4a8a852ded7e553a18#{vhs,ffmpeg,neovim,lua-language-server,stylua} -c nvim -l doc/assets/demo/record.lua
   ```

3. Inspect the first, the middle and the last frame of the GIF, and the frame of each beat.
4. Commit the GIF. Write `Recorded from commit <sha>.` in the commit body, with the commit that the recorder printed.

Never run the recorder automatically. Only the fetch of nui.nvim and conform.nvim needs the network, and it runs outside the session.

| Option | Effect |
| --- | --- |
| `--out DIR` | Also copy the GIF, the tape, the transcript and the status file to `DIR`. |
| `--rehearse` | Record a commit that is not on `origin/main` into `--out`. Publish nothing. |

## What a run does

1. It stops unless the worktree is clean and `HEAD` is an ancestor of `origin/main`.
2. It builds the pinned font and writes a fontconfig file that knows no other font.
3. It creates the session home in a new temporary directory under `/var/tmp`.
4. It runs the tape in VHS. ffmpeg reduces the GIF to 15 frames each second and 256 colors.
5. It runs the gates. Then it replaces `doc/assets/demo.gif`. It changes no other file.
6. It removes the temporary directory.

No hidden setup runs before the tape.

## The session

Each command runs in new user, mount, UTS, network and PID namespaces, as the mapped root.
There, `/home` holds only the account `demo`, `/tmp` is empty, and the host name is `demo`.
The network namespace has no interface but loopback.
The PID namespace ends each language server with the session.
The environment holds only `HOME`, `USER`, `LOGNAME`, `SHELL`, `PATH`, `TERM`, `COLORTERM`, `LANG` and the status file path.
`PATH` keeps your entries that resolve outside `/home`. Neovim, the Lua language server and StyLua must come from the pinned revision.

The session home holds these parts:

- `~/.local/share/nvim/site/pack/demo/start/hangar.nvim` is a clone of the recorded commit, without its remote.
- `~/.local/share/nvim/site/pack/demo/start/nui.nvim` and `conform.nvim` are at the commits that `scripts/deps.lua` of the recorded commit pins. So the demo shows the pair that the tests use.
- `~/.config/nvim/init.lua` is a copy of [fixture/init.lua](fixture/init.lua), the configuration that the README describes.
- `~/project` is a copy of [fixture/project](fixture/project): `greet.lua` and `.luarc.json`.

These are the limits of the session:

- The session has no network, no plugin manager, no registry and no Mason. It loads the three plugins as packages.
- The session has no nvim-dap, nvim-lint or nvim-treesitter. The tape opens only the LSP and Formatter tabs.
- Neovim, the Lua language server, StyLua, VHS, ffmpeg and the font come from the pinned nixpkgs revision.
- The session has the default color scheme.
- No hidden setup runs. The speed factor is 1. No stand-in exists.
- The Lua language server publishes no diagnostic for a file without a workspace root. So the project holds `.luarc.json`.

## Gates

A gate that fails publishes nothing. Each message starts with the name of its gate, such as `Story gate:`.

- **Source.** The worktree is clean, and `HEAD` is on `origin/main`. `--rehearse` skips the second check.
- **Tape.** The first typed line of the tape is hidden and enters the session.
- **Font.** The tape uses the pinned font family. `fc-match` resolves the regular and the bold style to that family in the pinned package.
- **Tools.** In the session, `nvim`, `lua-language-server` and `stylua` come from `/nix/store`, and `nvim --version` starts with `NVIM v0.12.6`.
- **Plugins.** The plugin clone is at the recorded commit. nui.nvim and conform.nvim are fetched at their pinned commits.
- **Clean trees.** The three plugin checkouts have no change before and after the tape.
- **Project.** Before the tape, `~/project` holds only the two fixture files, and no saved state exists. After it, `~/project` holds the same two files, equal to the fixture.
- **Beats.** Each `Wait+Screen` of the tape matches. A beat that fails stops VHS.
- **Statuses.** The shell ran `nvim greet.lua` two times, each with status 0.
- **Story.** The saved state disables `lua_ls` and `stylua` and holds nothing else.
- **Identifiers.** The transcript, without terminal controls, holds none of the patterns below.
- **Budget.** The GIF is 1280x720, 35 s or shorter, and 2 000 000 bytes or smaller.

The identifier gate searches for these patterns, with your account and host name:

- `-dirty`
- `/home/<account>` and `C:\Users\<account>`
- `<account>@` and `@<hostname>`
- An email address other than `git@<host>`

`greet.lua` calls the undefined global `prnt`. The first wait matches `Undefined global`, which only the language server prints.
