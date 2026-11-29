# SimultanAI (personal fork – @akaihola)

> ⚠️ This is a personal fork of
> [fairflai/SimultanAI](https://github.com/fairflai/SimultanAI).
> The `main` branch tracks upstream and adds only this README.
> Personal modifications live in the topic branches listed below.
> The [`akaihola`](https://github.com/akaihola/SimultanAI/tree/akaihola) branch merges all of them into one version to run.

## Upstream

|             |     |
| ----------- | --- |
| Upstream    | [fairflai/SimultanAI](https://github.com/fairflai/SimultanAI) |
| This fork   | [akaihola/SimultanAI](https://github.com/akaihola/SimultanAI) |
| Synced to   | `main` @ [d35c463](https://github.com/fairflai/SimultanAI/commit/d35c463) |
| Last synced | 2026-11-29 |

## Personal branches

| Branch | Description | Status |
| ------ | ----------- | ------ |
| [cloudflare-workers][b1] | Build the listening page for Cloudflare Workers (stacked on `next-16.4.6`) | — |
| [next-16.4.6][b2] | Update Next.js to 16.4.6, which clears the npm audit advisories | [PR #1][pr1] |
| [cloudflare-tunnel-config][b3] | Example cloudflared configuration file (stacked on `standalone`) | — |
| [standalone][b4] | `client/standalone.sh` runs server, page, tunnel and microphone on one PC | — |
| [listener-keepalive][b5] | The server pings the listeners every 30 s | — |

## Keeping the fork in sync

[livefork] generates this README and rebases the topic branches, and [git-knit] builds `akaihola` by merging them onto `upstream/main`.
The settings are in `.git/livefork.toml` and the template of this README in `.git/livefork-readme.md.j2`, both only in the working clone.
Run the commands in the repository root, with nothing modified or staged (`git status`).
Commit only on topic branches: `akaihola` is deleted and built again every time.
`livefork sync` pushes nothing here (`push = false` in the settings), every push below is explicit.

**Rebuild `akaihola`** after upstream or a topic branch got new commits.
No topic branch is rewritten.

```sh
git fetch upstream
git switch main && git branch -D akaihola
livefork knit
(cd server && npm ci && npm run verify) && (cd web && npm ci && npm run check) &&
  git push --force-with-lease origin akaihola
```

The last pushed version stays available as `origin/akaihola` until that push.
Without the deletion, git-knit fails whenever a topic commit was rewritten (amended or rebased): it tries to re-apply the old copy.

**Rebase the topic branches** onto the new upstream, before opening or updating a pull request or when the rebuild above reports a merge conflict.

```sh
git switch main && git branch -D akaihola
livefork sync
git merge-base --is-ancestor standalone cloudflare-tunnel-config &&
  git merge-base --is-ancestor next-16.4.6 cloudflare-workers && echo "stacks intact"
git switch akaihola
(cd server && npm ci && npm run verify) && (cd web && npm ci && npm run check) &&
  git push --force-with-lease origin main akaihola
```

`livefork sync` checks out every topic branch in turn, so none of them may be checked out in another worktree (`git worktree list`).
It also resets `main` to upstream and commits this README on it.
The rebased topic branches exist only in the working clone.
Push one with `git push --force-with-lease origin <branch>` when its copy on GitHub should change; for a branch with an open pull request (see the table) that rewrites the pull request.
On a rebase conflict `livefork sync` stops: resolve the files, `git add` them and run `GIT_EDITOR=true livefork continue`.

**After changing a branch that another one is stacked on**, move the stacked branch onto it, then rebuild `akaihola` as above.
`~1` means the stacked branch has one commit of its own.

```sh
git rebase --onto standalone cloudflare-tunnel-config~1 cloudflare-tunnel-config
git rebase --onto next-16.4.6 cloudflare-workers~1 cloudflare-workers
```

**If a rebuild fails**, git is left on the temporary branch `akaihola.rebuilt`.
Run `git cherry-pick --abort` if git reports a cherry-pick in progress, then `git switch main && git branch -D akaihola.rebuilt`.
After a failed `livefork sync` also run `livefork abort`, which puts the topic branches back.
A leftover `knit/backup/…` branch is the previous `akaihola` and can be deleted.

A new topic branch starts from upstream, not from this `main`: `git switch --no-track -c <name> upstream/main`, then `livefork add <name> -d "<description>"`.
In `.git/livefork.toml` a stacked branch comes before the branch it is stacked on, so that `git rebase` with `rebase.updateRefs` moves both together.

[b1]: https://github.com/akaihola/SimultanAI/tree/cloudflare-workers
[b2]: https://github.com/akaihola/SimultanAI/tree/next-16.4.6
[pr1]: https://github.com/fairflai/SimultanAI/pull/1
[b3]: https://github.com/akaihola/SimultanAI/tree/cloudflare-tunnel-config
[b4]: https://github.com/akaihola/SimultanAI/tree/standalone
[b5]: https://github.com/akaihola/SimultanAI/tree/listener-keepalive
[livefork]: https://github.com/akaihola/livefork
[git-knit]: https://github.com/akaihola/git-knit
