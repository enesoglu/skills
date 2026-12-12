# GitHub checks

Use a GitHub connector, the `gh` CLI, or the GitHub API. Keep the upstream repository explicit in tool calls. Discovery and review can run with read access, while local implementation needs isolated Git checkouts and publication requires authorized GitHub write access.

## Check whether an issue is available

1. Read the issue state, assignees, relevant labels, recent maintainer comments and timeline. Look for connected pull requests or branches and cross-references. A current assignment, accepted claim, or maintainer reservation is evidence that work is in progress. If the status of an old claim is unclear, report the uncertainty and link the comment.
2. Check the upstream's open pull requests, including drafts and PRs from forks. Search for issue references (`#123` in the same repository, `owner/project#123`, or the issue URL), plus distinctive terms from the report such as the failing behavior, test, component or error message. Inspect plausible matches. A GitHub `linked:pr` search covers closing links and leaves out work that uses other references or no issue number.
3. Inspect relevant closed or merged PRs and current upstream code for an existing fix, even if the issue is still open. Check why a comparable closed, unmerged PR stopped before recommending the same approach. Inspect related issues for an active implementation.
4. Page through relevant results or use a scoped listing within the user's research budget. Timeouts, truncated data, missing permissions and ambiguous matches count as uncertainty. Record the check time, scope and supporting links. Report `no match found` only for the sources actually checked. Repeat the check before work starts and immediately before publishing.

The GitHub CLI can use `gh issue view` for details, `gh api --paginate` with `repos/OWNER/REPO/issues/NUMBER/timeline` for events, and `gh pr list --state open` for open PRs. GitHub search can supplement the listing with references and terms. Consult [GitHub search qualifiers](https://docs.github.com/en/search-github/searching-on-github/searching-issues-and-pull-requests#search-for-linked-issues-and-pull-requests) and [timeline event types](https://docs.github.com/en/rest/using-the-rest-api/issue-event-types#cross-referenced).

## Publish a reviewed draft

Use the approved fork for an outside contribution. If no writable fork is available and creating one is outside the user's authorization, keep the reviewed commit local and report what is needed. Confirm the branch to push, the upstream base and head identity, and whether a PR for that head already exists. Avoid implicit pushes or fork creation by using an explicitly pushed head. The following example uses a personal fork and an already prepared PR body file.

```sh
gh pr create --repo owner/project --base main --head fork-owner:fix/issue-123 --draft --no-maintainer-edit --title 'Fix the reported behavior' --body-file pr-body.md
```

For an organization-owned fork, use the [GitHub REST API](https://docs.github.com/en/rest/pulls/pulls#create-a-pull-request). Send `POST /repos/owner/project/pulls` with the pushed fork branch and the prepared PR body.

```json
{
  "title": "Fix the reported behavior",
  "body": "Prepared PR description",
  "head": "fork-org:fix/issue-123",
  "base": "main",
  "draft": true,
  "maintainer_can_modify": false
}
```

If both repositories belong to the same organization, include `head_repo` with the fork's repository name.

Use the repo's own linking convention. A closing keyword such as `Fixes #123` applies when GitHub recognizes the link against the default branch and the PR resolves the issue. Use a plain reference if the project wants to keep the issue open until release or the change is partial.

After creation, query the returned PR to confirm its state, `isDraft`, head commit and repository, and base branch. Check the CI status for that head. Report missing or maintainer-gated fork checks as pending. The CLI's `gh pr create --dry-run` can still push, so use the read-only checks for previews. See [gh pr create](https://cli.github.com/manual/gh_pr_create) and [GitHub issue linking](https://docs.github.com/en/issues/tracking-your-work-with-issues/using-issues/linking-a-pull-request-to-an-issue).
