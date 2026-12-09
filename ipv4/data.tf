# Reads the platform pool back, including the allocations map that the ipam_pool resource does not expose.
data "ipam_pool" "platform" {
  id = ipam_pool.platform.id
}

# Reads one allocation by pool and ID. It duplicates the resource here, and shows the lookup a separate state would use.
data "ipam_allocation" "uks_dev_vnet" {
  pool = ipam_pool.uks_env["dev"].id
  id   = ipam_allocation.uks_dev_vnet.id
}
