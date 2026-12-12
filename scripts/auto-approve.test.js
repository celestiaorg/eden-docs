import { expect, test } from 'bun:test'
import { readFileSync } from 'node:fs'

const workflow = Bun.YAML.parse(
  readFileSync(new URL('../.github/workflows/auto-approve.yml', import.meta.url), 'utf8')
)
const job = workflow.jobs['auto-approve']
const AsyncFunction = Object.getPrototypeOf(async function () {}).constructor
const sweep = new AsyncFunction(
  'github',
  'getOctokit',
  'core',
  'context',
  'process',
  job.steps.at(-1).with.script
)

test('only sweeps from main can use the approval environment', () => {
  expect(Object.keys(workflow.on).sort()).toEqual(['schedule', 'workflow_dispatch'])
  expect(job.if).toBe("github.ref == 'refs/heads/main'")
})

test('reconciles new and existing approvals against checks and Devin threads', async () => {
  const pull = {
    number: 1,
    state: 'open',
    head: { sha: 'abc' },
    title: 'fix: [low] typo',
    user: { type: 'Bot', login: 'dependabot[bot]' }
  }
  const writes = []
  let reviews = []
  let conclusion = 'success'
  let threads = []
  const pulls = {
    list: () => [pull],
    get: () => ({ data: pull }),
    listReviews: () => reviews,
    createReview: () => {
      writes.push('approve')
      return { data: { id: 1 } }
    },
    dismissReview: ({ review_id }) => writes.push(review_id)
  }
  const paginate = method => method()
  const github = { rest: { pulls }, paginate }
  const reads = {
    paginate,
    rest: { checks: { listForRef: () => [{ status: 'completed', conclusion }] } },
    graphql: () => ({
      repository: { pullRequest: { reviewThreads: { nodes: threads, pageInfo: {} } } }
    })
  }
  const run = () =>
    sweep(
      github,
      () => reads,
      {
        info() {},
        error: console.error,
        setFailed: msg => {
          throw Error(msg)
        }
      },
      { repo: {} },
      { env: { APP_LOGIN: 'app[bot]' } }
    )
  await run()
  reviews = [
    { id: 1, user: { login: 'app[bot]' }, state: 'APPROVED' },
    { id: 2, user: { login: 'human' }, state: 'APPROVED' }
  ]
  await run()
  conclusion = 'failure'
  await run()
  conclusion = 'success'
  threads = [
    { isResolved: false, comments: { nodes: [{ author: { login: 'devin-ai-integration' } }] } }
  ]
  await run()
  expect(writes).toEqual(['approve', 1, 1])
})
