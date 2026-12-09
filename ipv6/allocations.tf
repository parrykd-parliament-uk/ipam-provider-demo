# A /64 subnet from the IPv6 child pool. /64 is the standard IPv6 subnet size.
resource "ipam_allocation" "uks_v6_subnet" {
  pool          = ipam_pool.uks_v6.id
  prefix_length = 64
  description   = "UK South IPv6 subnet"
}
