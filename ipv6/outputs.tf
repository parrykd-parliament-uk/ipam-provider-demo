# The IPv6 pool CIDRs, keyed by pool ID.
output "pool_cidrs" {
  description = "CIDRs of each IPv6 pool, keyed by pool ID."
  value = {
    (ipam_pool.platform_v6.id) = ipam_pool.platform_v6.cidrs
    (ipam_pool.uks_v6.id)      = ipam_pool.uks_v6.cidrs
  }
}

output "allocated_cidrs" {
  description = "CIDRs handed out by the IPv6 allocation requests."
  value = {
    uks_v6_subnet = ipam_allocation.uks_v6_subnet.cidr
  }
}
