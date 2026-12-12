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

A trusted author is a human with write, maintain, or admin permission.
Bot-authored PRs (including coding agents) and PRs from
people without write permission always need one human approval. The maintainer
who prompted an agent may give it.

The tier comes only from the PR title's conventional-commit `[low]`,
`[medium]`, or `[high]` tag. This repository does not lint PR titles.
Reviewers confirm the chosen tag.

## How it is enforced

Branch protection on `main` requires an approving review, code-owner review
for owned files, resolved review conversations, and passing `lint` and `deploy` checks.
The App also checks `linkChecker` before granting its approval. Unresolved threads from Devin or any other reviewer
block merging into `main`. Dependabot PRs run the Pages build and artifact
verification and skip the preview deployment because they lack deploy secrets.

The approval workflow runs from `main` after any of the three CI workflows
finishes. It checks all open PRs, including forks and stacked PRs. A fallback
sweep is scheduled twice an hour, but GitHub can delay scheduled runs by hours.
Maintainers can also dispatch the workflow manually from `main`.

The App approves a ready `[low]` or `[medium]` PR from a trusted author when
its head has at least one other check run and every other latest run has
finished with success, skipped, or neutral. Pending or missing check results
preserve an existing App approval. A completed failure or loss of eligibility
causes the sweep to dismiss it. A change to the title, draft status, author
permissions, or checks can leave an earlier approval in place until a sweep
runs. Branch protection enforces required checks and conversations at merge time.

## Administrator setup

eden-docs reuses the `celestia-auto-approve` GitHub App that auto-approves
celestia-node and celestia-app PRs.

1. Add this repository to the App's installation. The App needs the
   **Pull requests: write** and **Contents: write** repository permissions
   (metadata read is implicit). GitHub counts an App's approval only when the
   App has write access to the repository; with Pull requests alone its
   approvals exist but do not satisfy branch protection. The workflow still mints a
   token limited to pull requests.
2. Create an `auto-approve` environment whose deployment branches are limited
   to `main`. Store the App's client ID as the `AUTO_APPROVE_CLIENT_ID`
   variable and its private key as the `AUTO_APPROVE_PRIVATE_KEY` secret in
   that environment, not at repository level.
3. Confirm on a test PR that the App's approval counts toward the required
   approval, then retitle it to `[high]`, dispatch the sweep from `main`, and verify
   that the App dismisses its approval.
4. In branch protection for `main`, set required approvals to 1 and enable "Require review
   from Code Owners". Require the GitHub Actions `lint` and `deploy` checks and
   enable "Require conversation resolution before merging". Keep "Dismiss stale pull request approvals when new
   commits are pushed" and "Require approval of the most recent reviewable
   push" disabled.
5. Keep "Allow GitHub Actions to create and approve pull requests" disabled.
   The App, not `GITHUB_TOKEN`, supplies approvals.
