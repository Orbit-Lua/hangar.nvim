set shell := ["sh", "-cu"]
set windows-shell := ["cmd.exe", "/d", "/c"]

lua_paths := "lua tests scripts doc/assets/demo/record.lua doc/assets/demo/fixture/init.lua doc/assets/demo/fixture/tools/init.lua doc/assets/demo/fixture/install/init.lua"

# The project of the install tape stays out, because the tape formats it.
format_paths := lua_paths + " .luacheckrc doc/assets/demo/fixture/project doc/assets/demo/fixture/tools/project"

# Check formatting, lint, generated help, and run the core and integration specs
all: fmt-check lint doc-check test-core test-integration

# Rewrite Lua formatting
fmt:
    stylua {{ format_paths }} --config-path=.stylua.toml

# Check formatting without rewriting
fmt-check:
    stylua --check {{ format_paths }} --config-path=.stylua.toml

# Run Luacheck
lint:
    luacheck {{ lua_paths }}

# Check the files that are not Lua, with tools that Nix pins
[unix]
check-files:
    scripts/check-files.sh

# Format the files that are not Lua
[unix]
fmt-files:
    scripts/check-files.sh --fix

# Run one spec
test-spec spec:
    nvim --headless --clean -i NONE -l scripts/tests/run_suite.lua "{{ spec }}"

# Run hermetic core specs
test-core:
    nvim --headless --clean -i NONE -l scripts/tests/run_suite.lua tests/core

# Run specs that start other Neovim processes
test-integration:
    nvim --headless --clean -i NONE -l scripts/tests/run_suite.lua tests/integration

# Clone the test and help dependencies into .deps/
deps:
    nvim --headless --clean -u NONE -l scripts/deps.lua

# Generate doc/hangar.txt from the annotations
doc:
    nvim --headless --clean -u NONE -l scripts/doc.lua

# Fail when doc/hangar.txt is out of date or its help tags are invalid
doc-check:
    nvim --headless --clean -u NONE -l scripts/doc.lua --check
