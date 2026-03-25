import { createPublicClient, http } from 'viem'
import { sepolia, hardhat } from 'viem/chains'

const rpcUrl = process.env.RPC_URL ?? 'http://localhost:8545'
const chainId = Number(process.env.NEXT_PUBLIC_CHAIN_ID ?? 11155111)
const chain = chainId === 31337 ? hardhat : sepolia

export const publicClient = createPublicClient({
  chain,
  transport: http(rpcUrl),
})
