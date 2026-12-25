# endstate

Prove "done", "live", "sent" and "merged" by checking the end state instead of trusting a summary of it.

`endstate` is a single bash file with nothing to install: it uses the curl, git and sha256 tools your
machine already has. Each run answers one question, prints one line, and exits `0` VERIFIED, `1` FAIL
or `2` UNDETERMINED. Every check runs a known-positive control in the same breath, so a broken check
cannot pass for an answer.

**For** anyone who lets an AI agent or a script report that work is finished. **Status, 2026-12-24:** version 1.0.0,
tested in CI on Ubuntu and macOS (bash 3.2 and newer).

## Why

AI agents report success they didn't get, and reviewers (people and models alike) tend to believe
confident wording. "Deployed and verified" often means "the deploy command printed no error".

The checks agents run on themselves are weak too, because an empty result and a broken query look the same:

- `curl -s URL | grep -q text` fails the same way when the text is missing and when curl never connected.
- A soft-404 page answers 200, just like the real page.
- `git branch -r --contains` reads a local copy of the remote that can be hours stale, and a shallow
  CI clone says "not an ancestor" about commits it simply never downloaded.
- An empty search string matches every page.

`endstate` asks the live system, keeps "no" apart from "couldn't tell", and refuses inputs that can only pass.

## 60-second quickstart

```sh
git clone https://github.com/RIPRODUCTIONS/endstate && cd endstate
./endstate --self-test      # offline, about two seconds: every check, in both directions
./endstate --control        # one live check that must pass
./endstate http https://example.com 200 "Example Domain"

# optional: it is one file, put it anywhere on PATH
mkdir -p ~/.local/bin && install -m 0755 endstate ~/.local/bin/endstate
```

To take it back, delete that one file. `endstate` keeps no data and no settings file: it writes only to a temp
folder that it removes, and `git` checks may fetch the branch's commits into the repository you name.

## Checks

| Command | VERIFIED when | Control run in the same breath |
|---|---|---|
| `endstate http URL CODE ["TEXT"]` | the final status (redirects followed) is CODE and, if given, the body contains TEXT | the status must come back through endstate's own curl write-out marker; TEXT is only searched for after the matcher finds a marker planted in a copy of the body and misses it in the body itself |
| `endstate file PATH SHA256` | PATH is a regular file with exactly this sha256 | the hasher must reproduce the published sha256 of `abc` first |
| `endstate git REPO BRANCH SHA` | commit SHA is on BRANCH at REPO's remote (default `origin`), as the remote reports it now | the remote must list at least one branch, a fetched tip must equal the listed tip, and the ancestry query must accept the tip as its own ancestor |
| `endstate --control` | `https://example.com/` answers 200 and contains "Example Domain" | this is the control: run it beside your real checks |
| `endstate --self-test` | every check gives the right answer against a stubbed curl, local repositories and temp files | offline; no network |

| Exit | Word | Meaning |
|---|---|---|
| 0 | VERIFIED | the end state matches the claim |
| 1 | FAIL | it does not; the line says why |
| 2 | UNDETERMINED | could not tell: unreachable, an error, bad usage, or a control that did not pass. Never read it as a pass |

The first word of the output always agrees with the exit code.

## Examples

```console
$ endstate http https://example.com 200 "Example Domain"
VERIFIED: https://example.com -> 200, contains "Example Domain"

$ endstate http https://example.com 200 "zz-not-on-this-page"
FAIL: https://example.com -> 200, but its 577-byte body lacks "zz-not-on-this-page" (a soft-404 or the wrong page?)

$ endstate http https://staging.example.com/ 200 "Build"
UNDETERMINED: could not fetch https://staging.example.com/ (curl exit 6: curl: (6) Could not resolve host: staging.example.com)
```

Typical claims and the check that backs each one:

```sh
# "Deployed": the page serves this build, not just any 200
endstate http https://staging.example.com/version 200 "$(git rev-parse --short HEAD)"

# "Removed": the old page is really gone (checks are two-sided)
endstate http https://www.example.com/old-pricing 404

# "Uploaded": the file on disk is exactly the one you built
endstate file /srv/releases/app.tar.gz "$EXPECTED_SHA256"

# "Pushed": your current commit is on the remote branch
endstate git . feature/login "$(git rev-parse HEAD)"

# "Merged": the commit is on main at the remote
endstate git . main "$MERGE_COMMIT_SHA"
```

Squash and rebase merges create a new commit, so for "merged" check the SHA that landed on the target
branch, not the pull request's head. In a shallow clone (the CI default) an older commit is UNDETERMINED,
not FAIL: run `git fetch --unshallow` first.

In CI, as a step after the deploy:

```yaml
- name: Prove the deploy
  run: ./endstate http https://staging.example.com/version 200 "${{ github.sha }}"
```

Settings: `ENDSTATE_TIMEOUT` (http seconds, default 20), `ENDSTATE_REMOTE` (default `origin`), and
`ENDSTATE_CONTROL_URL` / `ENDSTATE_CONTROL_TEXT` to point `--control` at a page of your own.

## Use it in Claude Code / any agent

Add one line to `CLAUDE.md` (or `AGENTS.md`, your rules file, or the system prompt):

```markdown
Before you say "done", "live", "deployed", "sent" or "merged", prove it with `endstate` (see `endstate --help`) and paste its output line; exit 1 means it is not done, and exit 2 means you could not tell, which is not done either.
```

## Testing

`tests/run.sh` runs `bash -n`, shellcheck when it is installed, and the self-test under every distinct
bash on the machine (on macOS that includes `/bin/bash` 3.2). `tests/run.sh --live` adds `endstate --control`.
CI runs both on Ubuntu and macOS. There is nothing to deploy: a release is the `endstate` file on `main`.

Found a security problem? See [SECURITY.md](SECURITY.md).

## More

`endstate` grew out of running AI agents on real systems. The free essay
[Running a Company on Claude Agents: 12 Failure Modes and the Fixes](https://agent-ops-kit-5jb.pages.dev/)
walks through the failures behind it, and the same page describes the full Agent Ops Kit: the operating
rules, skills and fail-closed scripts this tool was taken from.

## License

MIT. See [LICENSE](LICENSE).
