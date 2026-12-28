//   pnpm exec node --test apps/web/test/whatsapp-send-rate.test.mjs
//
// Exercises the default send budget constant; full integration needs Nuxt.

import { test } from 'node:test'
import assert from 'node:assert/strict'

test('default WhatsApp send cap is conservative', async () => {
  const src = await import('node:fs/promises').then(fs => fs.readFile(
    new URL('../server/utils/whatsapp-send-rate.ts', import.meta.url),
    'utf8',
  ))
  assert.match(src, /DEFAULT_SENDS_PER_MINUTE = 20/)
})