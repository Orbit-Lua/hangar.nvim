# AGENTS Instructions

Preserve the setup options, mappings and persisted state unless the task changes their contracts. Linux and Windows are equal targets.

## Git

- Write commits in [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/) format.
- Start the type, the scope and the description in lowercase. Keep the case of code identifiers and proper nouns.
- For a non-trivial change, write a commit body that explains why.
- Mark a breaking change with `!` and a `BREAKING CHANGE:` footer.
- Author commits as the user alone. Add no agent trailers or links, such as `Co-Authored-By` or a session URL.
- Commit as the plan progresses.
- Before you push, squash related commits into one commit to keep the history clean.
- Push only after the user approves that push. A push is public and starts pipelines.

## Releases

- Version releases with [Semantic Versioning 2.0.0](https://semver.org/).
- Name each release tag with the `v` prefix and the version, such as `v1.2.3`.
- When you create a changelog, use [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/) format. Keep the format of an existing changelog.
- Release in this order:
  1. Update the version references and the changelog in one commit, such as `chore(release): prepare v1.2.3`.
  2. Push the commit to the default branch.
  3. Wait until the branch pipeline of that commit passes. The tag pipeline runs no checks.
  4. Tag that commit with an annotated tag: `git tag -a v1.2.3 -m "Release v1.2.3" <commit>`. Tag a release candidate as `v1.2.3-rc.1`.
  5. Push the tag alone: `git push origin v1.2.3`. The tag pipeline creates the GitHub release from the changelog section.
- Push the commit and the tag in separate pushes. Do not use `git push --follow-tags`. One push starts two overlapping pipelines, and a single runner queues the tag pipeline.

## Code

- Read configuration only from the `setup()` options. Do not require a module of the configuration that uses hangar.
- Never pick, bundle or guess tools or Mason package names. The consumer configuration declares each tool.
- Gate only the tools that the consumer enabled. Never enable an LSP server or start Tree-sitter where the consumer did not.
- Give each integration an `integrations.<name>` switch. A disabled integration leaves its backend untouched.
- Apply an integration when its plugin loads. Make each apply idempotent, so a repeated setup replaces behavior without stacked wrappers.
- Register no user command or mapping outside an open view.
- Keep a caller's `ui` table as the same object. Fill only its missing keys.
- Check the adapter's `unavailable()` before saving state. Persist intent before runtime changes.
- Import owners directly. Add a module only when its interface hides meaningful complexity.
- Use public plugin interfaces.
- Capture buffer identity before asynchronous work.
- Replace subscriptions during repeated setup.
- Preserve unexpected redraw errors with context.

## Platforms

- Build paths with `/`, which Neovim accepts on Windows.
- Use explicit executable names and argument lists for native commands.
- Keep just recipes valid under Unix `sh` and native Windows `cmd.exe`.

## Tests

- Add a test to the repo only when it guards behavior that no existing test covers.
- The test must fail when that behavior breaks. Weigh this before you add each test. A test that cannot fail hides the break that it claims to guard.
- Run throwaway tests freely to check your work.
- Keep throwaway tests out of the repo unless they meet the bar above.
- Name the protected contract and a mutation that breaks it in the report.
- Reject copied values, cosmetic snapshots, source substrings and mocks that reproduce implementation branches.
- Keep core specs hermetic: no network, installations or native tool execution.
- Restore resources and module caches even after failed assertions.
- Put fixtures below `vim.g.hangar_test_root` through `tests.helpers`.
- Reject skipped tests and uncaught editor errors through executed results.
- Pin each test and help dependency to a commit that exists on its remote.
- Pin telemetry.lua, the test reporter, to the commit of its release tag.
- Run `just all` before you finish.
- End the report with `Tests added`, `Tests updated` or `No tests added`, and its protected contract.

## Validation

- Load the `code-quality` skill before you change code.
- Run `just check-files` after you change a file that is not Lua. It needs Nix, which pins its tools, so `just all` leaves it out for Windows.
- Run `just fmt` to format the Lua files and `just fmt-files` to format the others.
- When you add a file in a new language, add its formatter and its linter to `scripts/check-files.sh`.

## CI

- Keep a CI check only when it catches a concrete failure that no existing check covers.
- Identify that failure before you add or keep the check.
- Apply the test rules to CI checks too.
- Run the repo's entry points against real inputs or isolated fixtures.
- Reject duplicate checks, source-text assertions, copied inventories and checks that only prove that a command or file exists. Such a check adds run time and catches no failure.
- Name CI files in kebab-case by purpose, such as `deploy-production.yml`.
- Keep reserved host filenames, including `.gitlab-ci.yml`.
- Name workflows in Title Case, such as `Deploy Production`.
- Keep the repository name out of workflow names.
- Name the workflow that validates the whole repository by its action alone, such as `Validate`.
- Name job IDs in snake_case, such as `build_image`.
- Start each GitHub step name with a verb, such as `Install Dependencies` or `Run Tests`.
- Preserve proper nouns and code identifiers when applying case.
- Prefer a specific purpose, such as `deploy-production.yml`, over a vague name, such as `production.yml`.
- Omit redundant host or artifact words, as in `github-action-build.yml` and `build-workflow.yml`.
- Name each workflow, job and step by its target and action.
- Keep job display names unique within the repository. Required checks select a job by its name.
- Update dispatch references, dependencies, release gates, required check contexts and badges together when renaming CI artifacts.
- Propagate command failures.
- Count a missing prerequisite or skipped required coverage as a failure. A skipped check otherwise reports success.
- Run the checks in branch and pull request pipelines, never in tag pipelines. A tag pipeline builds and smoke-tests any package, publishes it, and then creates the release. The branch pipeline already checked the tagged commit.
- Start each release job with a check that the tagged commit is on the default branch. A tag can point at a commit that no branch pipeline checked.
- Match release jobs to the tag format of the version, such as `v[0-9]+.[0-9]+.[0-9]+`.
- Protect the release tags. Only protected refs can read the release credentials.
- A tag pipeline uses the CI config of the tagged commit. Merge a CI change to the default branch before you tag.
- Run the checks in a workflow on `pull_request` and on `push` to branches.
- In a workflow with a `paths` filter, include each local action and each reusable workflow that the workflow uses. A change to one of them then starts the workflow.
- Run the release in a separate workflow on `push` of tags that match `v[0-9]+.[0-9]+.[0-9]+`. GitHub tag filters are globs, such as `v[0-9]+.[0-9]+.[0-9]+-*`.
- Check out release jobs with `fetch-depth: 0`, so that the ancestry check sees the default branch.
- Keep release secrets in an environment that allows only the release tags. Protect the tags with a tag ruleset.
- After you change these rules, audit the repo against them.
- Validate changes locally. Then verify the required CI on the pushed commit. The CI environment differs from the local one.
- Set a time limit for each job, such as `timeout-minutes` or `timeout`. A hung job otherwise holds a runner until the host limit.
- Report each uncovered contract and each unavailable check.

## Docs

- Keep each doc concise and plain. Each sentence must carry information.
- Write only standing rules in `AGENTS.md`. A standing rule changes how an agent does later, unrelated tasks.
- Record a fact about one place or one failure at its source: a code comment, a test, a commit body, an ADR or an issue.
- Generate a reference for options, commands and an API from the code. Write Markdown by hand only for content that no declaration holds. A hand-copied table goes stale.
- Give the reason of a rule in the same list item, when an agent cannot derive it. The reason decides the cases that the rule does not name.
- Write English docs in US English, to the [ASD-STE100](https://www.asd-ste100.org/) writing rules:
  - Give one instruction in each sentence.
  - Write instructions in the imperative and in the active voice.
  - Use one word for one meaning, and one meaning for one word.
  - An instruction has 20 words or fewer. A description has 25 words or fewer.
- Review each sentence over these limits. Split it if it holds more than one instruction or fact.
- Use a numbered list for three or more instructions in a fixed order, also across sentences.
- Write a set of full-sentence items, or of more than five items, as a bullet list. Otherwise, the set can stay in one sentence, even when the sentence is over the limits.
- Write a non-English doc in two passes:
  1. Write an English draft to these rules.
  2. Translate the draft:
     1. Keep its sentence boundaries and one term for each concept.
     2. Keep commands, paths and code unchanged.
     3. Use the natural word order of the target language.
- Explain non-obvious behavior in comments.
- Record each user-visible change in `CHANGELOG.md`.
- Document the public interface in annotation blocks with a `@tag`. Run `just doc` after you change one.
- Read [architecture](doc/architecture.md) before you change module boundaries or the setup options.
- Read the [guide](doc/guide.md) before you change user-visible behavior, persistence or layout.
- Read the [recorder guide](doc/assets/demo/README.md) before you change the recorder, its tape or its fixture.
