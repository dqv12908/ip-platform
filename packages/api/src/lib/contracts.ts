import CampaignFactoryAbi from '../../node_modules/@ipplatform/shared/src/abis/CampaignFactory.json' with { type: 'json' }
import CampaignAbi from '../../node_modules/@ipplatform/shared/src/abis/Campaign.json' with { type: 'json' }

export const campaignFactoryAbi = CampaignFactoryAbi as any
export const campaignAbi = CampaignAbi as any

export const factoryAddress = process.env.NEXT_PUBLIC_FACTORY_ADDRESS as `0x${string}` | undefined
export const factoryDeployBlock = BigInt(process.env.FACTORY_DEPLOY_BLOCK ?? '0')
