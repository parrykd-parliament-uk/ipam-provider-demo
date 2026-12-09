# merge combines the pool CIDRs into one map. The for expression covers the two environment pools.
output "pool_cidrs" {
  description = "CIDRs of each pool, keyed by pool ID."
  value = merge(
    { (ipam_pool.platform.id) = ipam_pool.platform.cidrs },
    { (ipam_pool.uks.id) = ipam_pool.uks.cidrs },
    { (ipam_pool.ukw.id) = ipam_pool.ukw.cidrs },
    { (ipam_pool.platform_v6.id) = ipam_pool.platform_v6.cidrs },
    { (ipam_pool.uks_v6.id) = ipam_pool.uks_v6.cidrs },
    { for key, pool in ipam_pool.uks_env : pool.id => pool.cidrs },
  )
}

output "reserved_cidrs" {
  description = "Reserved ranges in the platform pool."
  value       = { for key, allocation in ipam_allocation.reserved : key => allocation.cidr }
}

output "allocated_cidrs" {
  description = "CIDRs handed out by the allocation requests."
  value = {
    uks_dev_vnet    = ipam_allocation.uks_dev_vnet.cidr
    uks_prod_vnet   = ipam_allocation.uks_prod_vnet.cidr
    uks_prod_subnet = [for subnet in ipam_allocation.uks_prod_subnet : subnet.cidr]
    ukw_vnet        = ipam_allocation.ukw_vnet.cidr
    uks_v6_subnet   = ipam_allocation.uks_v6_subnet.cidr
  }
}

output "platform_allocations" {
  description = "Every allocation and child-pool carve-out in the platform pool, as read back by the data source."
  value       = data.ipam_pool.platform.allocations
}

# Values from the data source, so they can be compared with allocated_cidrs.
output "uks_dev_vnet_from_data_source" {
  description = "The UK South dev VNet, read back by ID with the allocation data source."
  value = {
    cidr          = data.ipam_allocation.uks_dev_vnet.cidr
    prefix_length = data.ipam_allocation.uks_dev_vnet.prefix_length
  }
}
