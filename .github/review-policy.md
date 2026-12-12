# Required review policy

PRs need independent human approval according to their risk tier, whatever
their base branch.
GitHub's native required approvals enforce it, and one small workflow,
`.github/workflows/auto-approve.yml`, supplies the approval for PRs that need
no human. The policy supplements CI; it does not replace it. It matches the
policy in celestia-node.
Approvals are not bound to a commit: they persist across later pushes.

## Review requirements

| Title tag | Independent human approvals         |
| --------- | ----------------------------------- |
| Low       | 0 for a trusted author; otherwise 1 |
| Medium    | 0 for a trusted author; otherwise 1 |
| High      | 1                                   |

A trusted author is a human with write, maintain, or admin permission, or
Dependabot. Other bot-authored PRs (including coding agents) and PRs from
people without write permission always need one human approval. The maintainer
who prompted an agent may give it.

The tier comes only from the PR title's conventional-commit `[low]`,
`[medium]`, or `[high]` tag. This repository does not lint PR titles.
Reviewers confirm the chosen tag.

## How it is enforced

Branch protection on `main` requires one approving review. Every 30 minutes,
the workflow on `main` checks all open PRs, including forks and stacked PRs.
A maintainer can also run the sweep manually from `main`.

The App approves a ready `[low]` or `[medium]` PR from a trusted author when
the head commit has at least one other check run and every other check run
has finished with success, skipped, or neutral. Any unresolved review thread
started by Devin also blocks auto-approval. Each sweep applies the same
criteria to existing App approvals and dismisses those that no longer qualify.
Between sweeps, a PR can retain its approval after its checks or threads change.

`CODEOWNERS` assigns reviewers for the policy, workflow, and agent instructions.
Enforcing their approval requires enabling “Require review from Code Owners”
in branch protection.

## Administrator setup

eden-docs reuses the `celestia-auto-approve` GitHub App that auto-approves
celestia-node and celestia-app PRs.

1. Add this repository to the App's installation. The App needs the
   **Pull requests: write** and **Contents: write** repository permissions
   (metadata read is implicit). GitHub counts an App's approval only when the
   App has write access to the repository; with Pull requests alone its
   approvals exist but do not satisfy the ruleset. The workflow still mints a
   token limited to pull requests.
2. Create an `auto-approve` environment whose deployment branches are limited
   to `main`. Store the App's client ID as the `AUTO_APPROVE_CLIENT_ID`
   variable and its private key as the `AUTO_APPROVE_PRIVATE_KEY` secret in
   that environment, not at repository level.
3. Confirm on a test PR that the App's approval counts toward the required
   approval, and that retitling to `[high]` dismisses it.
4. In the `main` ruleset, set required approvals to 1 and enable "Require review
   from Code Owners". Keep "Dismiss stale pull request approvals when new
   commits are pushed" and "Require approval of the most recent reviewable
   push" disabled.
5. Keep "Allow GitHub Actions to create and approve pull requests" disabled.
   The App, not `GITHUB_TOKEN`, supplies approvals.
