const fs = require('fs')
const path = require('path')

const contractsDir = path.resolve(__dirname, '..')
const outDir = path.join(contractsDir, 'out')
const abisDir = path.join(contractsDir, '..', 'shared', 'src', 'abis')

fs.mkdirSync(abisDir, { recursive: true })

const contracts = ['CampaignFactory', 'Campaign', 'IPToken']

for (const name of contracts) {
  const artifactPath = path.join(outDir, `${name}.sol`, `${name}.json`)
  const artifact = JSON.parse(fs.readFileSync(artifactPath, 'utf8'))
  const abiPath = path.join(abisDir, `${name}.json`)
  fs.writeFileSync(abiPath, JSON.stringify(artifact.abi, null, 2))
  console.log(`Exported ${name}.json`)
}

console.log(`ABIs exported to ${abisDir}`)
