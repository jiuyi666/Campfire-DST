import { mkdir, open, readFile, rename, stat, appendFile } from 'node:fs/promises'
import { createReadStream } from 'node:fs'
import { createHash } from 'node:crypto'
import { execFileSync } from 'node:child_process'
import { setTimeout as delay } from 'node:timers/promises'
import { fileURLToPath } from 'node:url'

process.chdir(fileURLToPath(new URL('.', import.meta.url)))
const folder = 'runtime/models'
const repo = 'https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/3260a77d6f04ad2a5b227b1915b6a1d148140fad/UD-IQ4_XS/'
const shards = [
  [1, 20516282464, '9ac1d6d207656af457571f7acd06896f0af1a71c40cd14ea1c99d2c1d2bd1832'],
  [2, 11520258240, '419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4']
]
const chunk = 16 * 1024 * 1024
let checked = false

function checkDirectConnection() {
  if (checked) return
  if (process.platform !== 'win32' || process.env.NODE_USE_ENV_PROXY === '1' || process.execArgv.includes('--use-env-proxy')) {
    throw Error('无法确认本机直连，未发起模型下载。')
  }
  const routeCheck = `
    $ErrorActionPreference = 'Stop'
    $hardware = @(Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | Select-Object -ExpandProperty ifIndex)
    $routes = @(Get-NetRoute | Where-Object { $_.DestinationPrefix -match '/[012]$' -and $_.DestinationPrefix -notlike 'ff00*' })
    if (-not $routes.Count -or ($routes | Where-Object { $_.InterfaceIndex -notin $hardware })) { 'tunnel' } else { 'direct' }
  `
  const mode = execFileSync('powershell.exe',['-NoProfile','-NonInteractive','-Command',routeCheck],{encoding:'utf8',windowsHide:true})
  if (mode.trim() !== 'direct') throw Error('检测到虚拟网络路由，无法保证直连。本次不下载，也不切换代理设置。')
  checked = true
}

async function verify(path, expected) {
  const hash = createHash('sha256')
  for await (const part of createReadStream(path)) hash.update(part)
  if (hash.digest('hex') !== expected) throw Error('SHA256 mismatch ' + path)
}

async function download([index, size, digest]) {
  const name = 'Qwen4-35B-A3B-UD-IQ4_XS-0000' + index + '-of-00002.gguf'
  const path = folder + '/' + name
  if (await stat(path).catch(() => null)) return verify(path, digest)
  checkDirectConnection()
  const temp = path + '.download'
  const journal = temp + '.done'
  const exists = await stat(temp).catch(() => null)
  const file = await open(temp, exists ? 'r+' : 'w+')
  const entries = exists ? await readFile(journal, 'utf8').catch(() => '') : ''
  const done = new Set(entries.slice(0,entries.lastIndexOf('\n') + 1).split('\n').filter(Boolean).map(Number))
  const count = Math.ceil(size / chunk)
  let next = 0
  async function worker() {
    while (next < count) {
      const part = next++
      if (done.has(part)) continue
      const start = part * chunk
      const end = Math.min(size, start + chunk) - 1
      for (let attempt = 1; ; attempt++) {
        try {
          const response = await fetch(repo + name + '?download=true&part=' + part, {
            headers: {Range: 'bytes=' + start + '-' + end}, signal: AbortSignal.timeout(90000)
          })
          if (response.status !== 206 || response.headers.get('content-range') !== 'bytes ' + start + '-' + end + '/' + size) {
            await response.body?.cancel()
            throw Error('Unexpected response ' + response.status)
          }
          const bytes = new Uint8Array(await response.arrayBuffer())
          if (bytes.length !== end - start + 1) throw Error('Incomplete response')
          const result = await file.write(bytes, 0, bytes.length, start)
          if (result.bytesWritten !== bytes.length) throw Error('Incomplete write')
          await appendFile(journal, part + '\n')
          done.add(part)
          if (done.size % 10 === 0) console.log(new Date().toISOString(), name, done.size, '/', count)
          break
        } catch (error) {
          console.warn(index, part, attempt, error.message)
          if (attempt >= 9) throw error
          await delay(Math.min(30000, 1500 * attempt))
        }
      }
    }
  }
  try {
    await Promise.all(Array.from({length: index === 1 ? 14 : 5}, worker))
  } finally {
    await file.close()
  }
  await verify(temp, digest)
  await rename(temp, path)
  console.log('Verified', name)
}

await mkdir(folder, {recursive: true})
await Promise.all(shards.map(download))
