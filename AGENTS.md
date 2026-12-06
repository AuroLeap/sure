# Repository guidance


<!-- BEGIN shared-rules -->
## Shared rules for every household repo

<!-- Copied from HomeHub docs/AGENT_SHARED_RULES.md by
scripts/registry/sync_agent_rules.py. Change the rules there, not here. -->

These rules are the same in every repo the Owner keeps, so a session started
from any repo's top folder works the same way and points back to HomeHub, the
household's private coordination repo. On branches, where work is tracked,
tests and review, this section wins over anything older elsewhere in this
guide; in a fork, the upstream's guidance still governs code style and
contributions.

**This repo:** sure. Open items: HomeHub's work ledger. Requirement spine: none of its own; it is a fork of we-promise/sure. Development branch: `auroleap-bank-stale-capability`.

### Branches

- **The development branch** is `dev` in every repo the Owner keeps (the
  Owner, 2026-12-04); a fork uses the branch this repo's line above names.
  All work comes back to it: it is where changes are integrated and tested
  before anything reaches `main`. Feature branches are optional. A repo that
  runs the ai-template kit names `dev` as its trunk (`docs/process.toml`
  `[policies] trunk`), so its generated views are refreshed and checked there.
- **Local agent runs** (the Codex queue on the Owner's computer) build on
  their provider's online branch with `dev` merged in first, and the work is
  merged back into `dev` once its cross-family review is clean.
- **Cloud sessions** (Claude Code on the web, Claude Duet, and other
  providers' hosted agents) work on their provider's online branch,
  `<provider>_online` (`claude_online` for Claude). Before starting, merge any
  changes from `origin/dev` into it. Commit there and push the
  online branch, so the work is reachable away from the Owner's computer.
  Never push the development branch or `main`, and open no pull request unless
  the Owner asks.
- **Local sessions** (on the Owner's own computer) work on the development
  branch (`dev`, or the branch a fork's line above names) and merge `main`
  into it when `main` has something new. When an online branch holds changes
  the development branch does not have yet, ask the Owner whether to take them
  before merging. Local sessions commit, and push the development branch once
  the cross-family review is clean (the Owner, 2026-12-05). In a public repo
  (projectm, systemless, sure), check that the privacy hooks are on before
  committing or pushing: `git config core.hooksPath` names the folder that
  HomeHub's `scripts/privacy/public-repo-hooks/README.md` gives for that repo,
  and that folder holds the hooks (git skips a missing hook silently). They
  block a commit or push when the scanner finds private or secret information.

### Where the work is tracked

- **Open items and planned work live in HomeHub:** Owner decisions in
  `docs/requirements/open-items.toml`, and every other item as one file in
  `docs/work/`. HomeHub is the one list of what is still queued, so a repo
  keeps no TODO list, backlog or open-items file of its own. File new work
  there by HomeHub's AGENTS.md; a session that cannot reach HomeHub names the
  item in its report so a HomeHub session files it.
- **The exceptions** are the repos whose row in HomeHub's
  `docs/requirements/objectives.toml` says `ledger = "own"`. They keep their
  own ledger, and HomeHub links to it.
- **The objective** each repo serves is in its README under the `vision`
  anchor (forks excepted), and HomeHub's objectives registry links there.

### Requirements and tests

- **The spine is the source of truth, not the tests.** A repo with a
  requirement spine keeps it current as the ai-template kit describes
  (`project-trajectory/PROCESS.md`): change the requirement first, then the
  code and the tests that trace to it.
- **Tests follow the user.** Test cases check what the user expects: walk
  through the app as a user would, through its failure modes, and verify the
  core behaviour. Low-level unit tests are welcome where they catch small
  defects, but the user's path comes first.
- **Tests can go.** Delete or refactor test cases whenever that helps
  long-term maintenance, as long as every requirement stays covered.
- **A row that only restates an Owner ruling needs no sign-off** (the Owner,
  2026-12-05). When a requirement or test row says no more than a ruling the
  Owner has already recorded (an open item closed in HomeHub, or a ruling
  quoted in the repo's status log), the session or agent run that delivers it
  moves the row out of draft once the tests that trace to it pass, and names
  the ruling in the status log. A row that adds intent the Owner has not ruled
  on stays in draft for the Owner. For these rows this wins over a repo's
  older rule that rows or gates wait for human approval; advancing a gate
  itself stays the Owner's.

### Review

- **Every change gets a cross-family review** before it is pushed or handed
  over: a CLI agent of a different model family from the author, at low
  effort: Claude (Opus 5.5), agy (Neon) or Codex (Sol 6.2), whichever is
  available. Record the reviewer and what changed because of the review in the
  commit message or the repo's status log. If no other family is available,
  say so and record which review ran instead.
<!-- END shared-rules -->

## Working in the repository

- Read [architecture and conventions](docs/llm-guides/architecture.md) before changing code, and the relevant [task guides](docs/llm-guides/README.md).
- Rails code lives in `app/`; keep business logic in models, concerns and POROs, with thin controllers. JavaScript is in `app/javascript/`, components in `app/components/`, assets in `app/assets/`, and configuration in `config/`.
- Minitest tests mirror `app/` under `test/`; fixtures are in `test/fixtures/`. Migrations and schema are in `db/`, scripts in `bin/`, shared libraries in `lib/`.
- Use `Current.user` and `Current.family`, never `current_user` or `current_family`. Preserve family tenancy and existing authorization boundaries.
- Prefer built-in Rails patterns and established dependencies. New dependencies need a strong technical or business reason. Keep changes focused, readable and consistent with nearby code.
- Ruby uses two-space indentation, `snake_case` methods/variables and `CamelCase` classes. JavaScript uses `lowerCamelCase` variables/functions and `PascalCase` classes; follow Biome. Keep domain logic out of ERB.
- Never commit secrets; use environment variables and `.env.local` for local configuration.
- Do not start `rails server`, touch `tmp/restart.txt`, run `rails credentials`, or automatically run migrations. Setup and database commands in the [development guide](docs/llm-guides/development.md) are for explicitly requested environment work.
- New migrations use the current Rails migration version; leave historical migration versions intact.

## Tests and pull requests

- Use Minitest and fixtures for behavioral tests, with Mocha and VCR where needed. RSpec/rswag is for OpenAPI documentation only. Follow the [testing guide](docs/llm-guides/testing.md).
- Run `bin/rails test` and ensure it is green before pushing. Before opening a PR, run **all** checks in the [pre-PR checklist](docs/llm-guides/development.md#before-opening-a-pull-request): full Rails tests, applicable system tests, Ruby and ERB lint, Biome and Brakeman. Only create the PR when all required checks pass.
- Commits use imperative subjects of at most 72 characters, with rationale and issue references where relevant. Target `main` with small, cohesive changes.
- PRs explain the problem, resulting behavior and validation; link issues and include screenshots for UI changes and migration notes when applicable. Ensure CI passes and the branch is up to date before requesting review; see [CONTRIBUTING.md](CONTRIBUTING.md).

## UI changes

When touching ERB, view components or CSS, follow the [design system guide](docs/llm-guides/design-system.md):

- Use functional tokens from `app/assets/tailwind/sure-design-system.css`, such as `bg-container`, `text-primary`, `border-primary`, `bg-warning/10` and `text-destructive`. No raw Tailwind palette classes or hex literals.
- Check `app/components/DS/` first for alerts, badges, buttons, disclosures, dialogs and inputs. Use existing `DS::*` primitives.
- If the same hand-built shape appears at least twice in a diff with no DS equivalent, propose a new `DS::*` primitive before the second copy lands.
- Use the `icon` helper, never `lucide_icon` directly; no raw SVG outside DS primitives. Use `t()` for user-facing strings and scale tokens instead of arbitrary pixel values when a scale token fits.
- Adding styles to `app/assets/tailwind/sure-design-system.css` or `app/assets/tailwind/application.css` requires explicit permission.
- Reviewers escalate DS reuse and repeated-shape violations to close/rewrite; token and icon/SVG/localization/scale violations are request-changes.

## API changes

Adding or modifying `app/controllers/api/v1/` endpoints requires Minitest behavioral coverage and corresponding **documentation-only** rswag specs in `spec/requests/api/v1/`. Reusable schemas belong in `spec/swagger_helper.rb`; regenerate `docs/api/openapi.yaml` with `RAILS_ENV=test bundle exec rake rswag:specs:swaggerize` after changes.

**Post-commit API consistency:** after every API endpoint commit, follow the [API checklist](docs/llm-guides/api-endpoint-consistency.md): Minitest coverage, no behavioral assertions in rswag, and the shared `X-Api-Key` authentication pattern in those tests/specs.

## Provider and feature work

- Read [provider sync guidance](docs/llm-guides/providers.md) when changing imports, pending transactions, FX metadata or diagnostics. Use `DebugLogEntry.capture(...)` for support-relevant failures and partial responses, with provider/source metadata and family/account-provider context where available.
- For securities providers, follow [adding a securities provider](docs/llm-guides/adding-a-securities-provider.md).
- For feature rollout, follow [preview-feature gating](docs/llm-guides/gating-a-preview-feature.md); for goals, read the [Goals guide](docs/llm-guides/goals.md).
