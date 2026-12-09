# The IPv6 root pool. A pool holds one address family, so IPv6 needs its own root.
# fd00::/48 is in the IPv6 unique local range (ULA), the private equivalent of 10.0.0.0/8.
resource "ipam_pool" "platform_v6" {
  id          = "platform-v6"
  cidrs       = ["fd00::/48"]
  description = "Private IPv6 space (ULA)"
  labels = {
    owner = "platform"
  }
}

# IPv6 child pool, carved as the next free /52 from the IPv6 root.
resource "ipam_pool" "uks_v6" {
  id            = "uks-v6"
  parent_pool   = ipam_pool.platform_v6.id
  prefix_length = 52
  labels = {
    region = "uks"
  }

  lifecycle {
    replace_triggered_by = [ipam_pool.platform_v6.cidrs]
  }
}
