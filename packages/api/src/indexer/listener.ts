import { type Log, parseAbiItem } from 'viem'
import { publicClient } from '../lib/viem.js'
import { campaignFactoryAbi, campaignAbi, factoryAddress, factoryDeployBlock } from '../lib/contracts.js'
import { prisma } from '../db/client.js'
import {
  handleCampaignCreated,
  handleCampaignApproved,
  handleCampaignRejected,
  handleFundsCommitted,
  handleCampaignFinalized,
  handleTokensClaimed,
  handleRefundClaimed,
} from './handlers.js'

// Watch all campaign addresses for events
const campaignWatchers = new Set<string>()

function watchCampaignEvents(campaignAddress: `0x${string}`) {
  if (campaignWatchers.has(campaignAddress)) return
  campaignWatchers.add(campaignAddress)

  const events = [
    { name: 'CampaignApproved', handler: (log: Log) => handleCampaignApproved(campaignAddress) },
    { name: 'CampaignRejected', handler: (log: Log) => handleCampaignRejected(campaignAddress) },
    {
      name: 'FundsCommitted',
      handler: (log: Log & { args: any }) => handleFundsCommitted(campaignAddress, log),
    },
    {
      name: 'CampaignFinalized',
      handler: (log: Log & { args: any }) => handleCampaignFinalized(campaignAddress, log),
    },
    {
      name: 'TokensClaimed',
      handler: (log: Log & { args: any }) => handleTokensClaimed(campaignAddress, log),
    },
    {
      name: 'RefundClaimed',
      handler: (log: Log & { args: any }) => handleRefundClaimed(campaignAddress, log),
    },
  ]

  for (const { name, handler } of events) {
    const event = campaignAbi.find((e: any) => e.type === 'event' && e.name === name)
    if (!event) continue

    publicClient.watchContractEvent({
      address: campaignAddress,
      abi: campaignAbi,
      eventName: name,
      onLogs: (logs) => {
        for (const log of logs) {
          handler(log as any).catch((err: Error) =>
            console.error(`[indexer] Error handling ${name}:`, err),
          )
        }
      },
    })
  }

  console.log(`[indexer] Watching events for campaign ${campaignAddress}`)
}

export async function startIndexer() {
  if (!factoryAddress) {
    console.warn('[indexer] NEXT_PUBLIC_FACTORY_ADDRESS not set, skipping indexer')
    return
  }

  console.log(`[indexer] Starting indexer from block ${factoryDeployBlock}`)

  // Backfill: fetch historical CampaignCreated events
  await backfill()

  // Watch for new CampaignCreated events
  publicClient.watchContractEvent({
    address: factoryAddress,
    abi: campaignFactoryAbi,
    eventName: 'CampaignCreated',
    onLogs: (logs) => {
      for (const log of logs) {
        handleCampaignCreated(log as any)
          .then(() => watchCampaignEvents((log as any).args.campaignAddress))
          .catch((err) => console.error('[indexer] Error handling CampaignCreated:', err))
      }
    },
  })

  console.log('[indexer] Watching for new campaigns')
}

async function backfill() {
  if (!factoryAddress) return

  // Get last synced block
  const state = await prisma.indexerState.upsert({
    where: { id: 1 },
    update: {},
    create: { id: 1, lastSyncedBlock: factoryDeployBlock },
  })

  const fromBlock = BigInt(state.lastSyncedBlock) > factoryDeployBlock ? BigInt(state.lastSyncedBlock) : factoryDeployBlock
  const currentBlock = await publicClient.getBlockNumber()

  if (fromBlock >= currentBlock) {
    console.log('[indexer] Already up to date')
    // Still need to watch existing campaigns
    const campaigns = await prisma.campaign.findMany({ select: { contractAddress: true } })
    for (const c of campaigns) {
      watchCampaignEvents(c.contractAddress as `0x${string}`)
    }
    return
  }

  console.log(`[indexer] Backfilling from block ${fromBlock} to ${currentBlock}`)

  // Fetch all CampaignCreated events
  const logs = await publicClient.getContractEvents({
    address: factoryAddress,
    abi: campaignFactoryAbi,
    eventName: 'CampaignCreated',
    fromBlock,
    toBlock: currentBlock,
  })

  for (const log of logs) {
    await handleCampaignCreated(log as any)
    const campaignAddress = (log as any).args.campaignAddress as `0x${string}`
    watchCampaignEvents(campaignAddress)

    // Backfill campaign-level events
    const campaignLogs = await publicClient.getContractEvents({
      address: campaignAddress,
      abi: campaignAbi,
      fromBlock,
      toBlock: currentBlock,
    })

    for (const cLog of campaignLogs) {
      const eventName = (cLog as any).eventName
      switch (eventName) {
        case 'CampaignApproved':
          await handleCampaignApproved(campaignAddress)
          break
        case 'CampaignRejected':
          await handleCampaignRejected(campaignAddress)
          break
        case 'FundsCommitted':
          await handleFundsCommitted(campaignAddress, cLog as any)
          break
        case 'CampaignFinalized':
          await handleCampaignFinalized(campaignAddress, cLog as any)
          break
        case 'TokensClaimed':
          await handleTokensClaimed(campaignAddress, cLog as any)
          break
        case 'RefundClaimed':
          await handleRefundClaimed(campaignAddress, cLog as any)
          break
      }
    }
  }

  // Update last synced block
  await prisma.indexerState.update({
    where: { id: 1 },
    data: { lastSyncedBlock: Number(currentBlock) },
  })

  console.log(`[indexer] Backfill complete, synced to block ${currentBlock}`)
}
