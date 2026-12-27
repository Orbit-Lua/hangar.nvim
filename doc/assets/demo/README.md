# Record the demo

[record.lua](record.lua) records the README GIFs in disposable sessions, one for each tape.
A session cannot read your Neovim configuration, your data or your home directory.

| Asset | Tape | Story |
| --- | --- | --- |
| `doc/assets/demo.gif` | [demo.tape](demo.tape) | Hangar turns off the Lua language server and the StyLua formatter. After a restart of Neovim, both stay off. |
| `doc/assets/tools.gif` | [tools.tape](tools.tape) | Hangar turns off the Luacheck linter and the Lua parser. After a restart, the buffer has no warning, and its colors come from the syntax file. |
| `doc/assets/install.gif` | [install.tape](install.tape) | StyLua is missing. Hangar installs it with Mason, and conform.nvim formats the buffer with it. |

## Record

The host needs Linux with user namespaces, Nix and Git.
It also needs Bash, `script` and `unshare` from util-linux, and `fc-match` from fontconfig.
One nixpkgs revision pins [VHS](https://github.com/charmbracelet/vhs), ffmpeg, Neovim, the Lua language server, StyLua, Luacheck, the tools that Mason needs and the font.

1. Commit the recorder, the tapes and the fixtures. Push the commit to `main`.
2. Run the recorder from the repository root:

   ```sh
   nix shell github:NixOS/nixpkgs/9166c1c574e359658c018c4a8a852ded7e553a18#{vhs,ffmpeg,neovim,lua-language-server,stylua,luajitPackages.luacheck,curl,unzip,gzip,gnutar,bashInteractive,coreutils,gnused,gnugrep} -c nvim -l doc/assets/demo/record.lua
   ```

3. Inspect the first, the middle and the last frame of each GIF, and the frame of each beat.
4. Commit the GIFs. Write `Recorded from commit <sha>.` in the commit body, with the commit that the recorder printed.

Never run the recorder automatically. The plugin fetches need the network and run outside the session. The session of `install.tape` also needs the network.

| Option | Effect |
| --- | --- |
| `--out DIR` | Also copy the GIF, the tape, the transcript and the status file of each tape to `DIR/<tape>`. |
| `--rehearse` | Record a commit that is not on `origin/main` into `--out`. Publish nothing. |
| `--tape NAME` | Rehearse only this tape. |

## What a run does

1. It stops unless the worktree is clean and `HEAD` is an ancestor of `origin/main`.
2. It builds the pinned font and writes a fontconfig file that knows no other font.
3. For each tape, it creates a new session home in a temporary directory under `/var/tmp`.
4. It runs each tape in VHS. ffmpeg reduces each GIF to 15 frames each second and 256 colors.
5. It runs the gates. Then it replaces all GIFs in `doc/assets/`, or none. It changes no other file.
6. It removes the temporary directory.

Before `tools.tape`, a hidden setup copies the bundled Lua parser. Before `install.tape`, a hidden setup downloads the Mason registry.

## The session

Each command runs in new user, mount, UTS, network and PID namespaces, as the mapped root.
There, `/home` holds only the account `demo`, `/tmp` is empty, and the host name is `demo`.
The network namespace has no interface but loopback. Only `install.tape` uses the network of the host.
The PID namespace ends each language server with the session.
The environment holds only `HOME`, `USER`, `LOGNAME`, `SHELL`, `PATH`, `TERM`, `COLORTERM`, `LANG` and the status file path.
`PATH` keeps your entries that resolve outside `/home`. The tools that `TAPES` lists for the tape must come from the pinned revision.
For `install.tape`, `PATH` keeps only the `/nix/store` entries that hold no StyLua.

The session home holds these parts:

- `~/.local/share/nvim/site/pack/demo/start/hangar.nvim` is a clone of the recorded commit, without its remote.
- The other plugins of the tape stand beside it. `scripts/deps.lua` of the recorded commit pins nui.nvim, conform.nvim and nvim-lint. `PLUGINS` in `record.lua` pins mason.nvim and nvim-treesitter.
- `~/.config/nvim/init.lua` is a copy of the `init.lua` in the fixture of the tape: [fixture](fixture), [fixture/tools](fixture/tools) or [fixture/install](fixture/install).
- `~/project` is a copy of the `project` directory in the same fixture.

These are the limits of the session:

- The session has no plugin manager. It loads the plugins as packages.
- Only `install.tape` has Mason and the network. Its `init.lua` pins a release of the Mason registry, which sets the version of StyLua.
- The session has no compiler. So the parser of `tools.tape` is the one that Neovim bundles, at the path where nvim-treesitter installs parsers.
- No session has nvim-dap. No tape opens the DAP or the Package tab.
- Neovim, the Lua language server, Luacheck, the StyLua of `demo.tape`, VHS, ffmpeg and the font come from the pinned nixpkgs revision.
- The session has the default color scheme.
- The speed factor is 1. No stand-in exists.
- The Lua language server publishes no diagnostic for a file without a workspace root. So the project of `demo.tape` holds `.luarc.json`.

## Gates

A gate that fails publishes nothing. Each message starts with the name of its gate, such as `Story gate:`.

- **Source.** The worktree is clean, and `HEAD` is on `origin/main`. `--rehearse` skips the second check.
- **Tape.** The first typed line of each tape is hidden and enters the session.
- **Font.** The tape uses the pinned font family. `fc-match` resolves the regular and the bold style to that family in the pinned package.
- **Tools.** In the session, each tool that `TAPES` lists for the tape comes from `/nix/store`, and `nvim --version` starts with `NVIM v0.12.6`.
- **Plugins.** The plugin clone is at the recorded commit. Each other plugin is fetched at its pinned commit. The Mason registry has the pinned checksum.
- **Clean trees.** The plugin checkouts have no change before and after each tape.
- **Project.** Before each tape, `~/project` equals the fixture, and no saved state exists. After it, the files equal the fixture again. After `install.tape`, `greet.lua` equals the output of the installed StyLua.
- **Beats.** Each `Wait+Screen` of a tape matches. A beat that fails stops VHS.
- **Statuses.** The shell ran only the commands that `TAPES` lists for the tape, each with status 0.
- **Story.** The saved state disables only the tools that `TAPES` lists for the tape.
- **Identifiers.** The transcript, without terminal controls, holds none of the patterns below.
- **Budget.** Each GIF is 1280x720 and 2 000 000 bytes or smaller. `demo.gif` is 35 s or shorter. The other two are 30 s or shorter.

The identifier gate searches for these patterns, with your account and host name:

- `-dirty`
- `/home/<account>` and `C:\Users\<account>`
- `<account>@` and `@<hostname>`
- An email address other than `git@<host>`

In the first two fixtures, `greet.lua` calls the undefined global `prnt`. Only the language server prints `Undefined global`, and only Luacheck prints `undefined variable`.
