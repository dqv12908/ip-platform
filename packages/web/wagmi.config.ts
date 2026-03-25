import { defineConfig } from '@wagmi/cli'
import { readFileSync } from 'fs'
import { resolve } from 'path'

function loadAbi(name: string) {
  const filePath = resolve(__dirname, '..', 'shared', 'src', 'abis', `${name}.json`)
  return JSON.parse(readFileSync(filePath, 'utf8'))
}

export default defineConfig({
  out: 'src/generated.ts',
  contracts: [
    { name: 'CampaignFactory', abi: loadAbi('CampaignFactory') },
    { name: 'Campaign', abi: loadAbi('Campaign') },
    { name: 'IPToken', abi: loadAbi('IPToken') },
  ],
})
