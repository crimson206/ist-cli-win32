#!/usr/bin/env node
/**
 * web-oneliner-drive.mjs — drive the REAL web VSCode integrated terminal (:8080, docker context) to
 * run the owner one-liner E2E (scripts/owner-web-e2e.ps1), then read the result file over SSH.
 * Proves the owner's browser one-liner path (admin/UAC + install + smoke). Reuses vscode-web-driver.
 */
import { connect } from '../../vscode-web-driver/dist/index.js'
import { spawnSync } from 'node:child_process'

const GE = '/home/crimson/manager24/workspace-center/integrated-session-tools/experimental/conpty-attach/scripts/guest-exec.py'
const OUT = 'C:\\Users\\Public\\owner_web.txt'
const CMD = 'powershell -NoProfile -ExecutionPolicy Bypass -File C:\\ist-build\\owner-web-e2e.ps1'
const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const log = (m) => console.log(`[web-e2e] ${m}`)
function sx(mode, payload) {
  const r = spawnSync('python3', [GE, mode, payload], { encoding: 'utf8', maxBuffer: 32 << 20 })
  try { return JSON.parse(r.stdout) } catch { return { out: '', err: r.stderr || '', rc: -1 } }
}
const read = (p) => (sx('ps', `if (Test-Path '${p}') { Get-Content -Raw '${p}' } else { 'MISSING' }`).out || '')

async function main() {
  sx('ps', `Remove-Item -Force -ErrorAction SilentlyContinue '${OUT}'; 'cleaned'`)
  log('connecting to web VSCode :8080 (headless)…')
  const vs = await connect('http://localhost:8080', { headless: true, workbenchTimeout: 180000 })
  try {
    await vs.openTerminal()
    await vs.newTerminal()
    await sleep(6000)
    await vs.typeInTerminal(`echo ready\n`)
    await sleep(1500)
    log('running owner one-liner E2E in the web terminal…')
    await vs.typeInTerminal(`${CMD}\n`)
    for (let i = 0; i < 70; i++) {
      await sleep(2000)
      if (/DONE_OWNER_WEB/.test(read(OUT))) { log(`done after ~${(i + 1) * 2}s`); break }
    }
    await vs.captureTerminal().catch(() => null)
  } finally {
    await vs.close().catch(() => {})
  }
  const out = read(OUT)
  console.log('\n===== C:\\Users\\Public\\owner_web.txt =====\n' + out.trim() + '\n==========================================')
  process.exit(/DONE_OWNER_WEB/.test(out) ? 0 : 1)
}
main().catch((e) => { console.error('[web-e2e] FATAL', e); process.exit(1) })
