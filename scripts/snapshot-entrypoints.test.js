import { expect, test } from 'bun:test'
import { lstat, readFile } from 'node:fs/promises'

test('both snapshot entrypoints ship the same standalone script', async () => {
  const scripts = []
  for (const name of ['init-1-ev-reth-snapshot.sh', 'init-2-ev-node-snapshot.sh']) {
    const path = new URL(`../public/eden-artifacts/${name}`, import.meta.url)
    expect((await lstat(path)).isFile()).toBe(true)
    scripts.push(await readFile(path, 'utf8'))
  }
  expect(scripts[0]).toStartWith('#!/bin/bash\n')
  expect(scripts[1]).toBe(scripts[0])
})
