# The root pool. It lists the CIDRs it owns and has no parent.
resource "ipam_pool" "platform" {
  id          = "platform"
  cidrs       = ["10.0.0.0/8"]
  description = "All private IPv4 space"
  labels = {
    owner = "platform"
  }
}

# Child pools carved at explicit CIDRs.
resource "ipam_pool" "uks" {
  id          = "uks"
  parent_pool = ipam_pool.platform.id
  cidr        = "10.1.0.0/16"

  # Changing the platform CIDRs replaces this pool, so it is replaced with them.
  lifecycle {
    replace_triggered_by = [ipam_pool.platform.cidrs]
  }
}

# A second regional child pool, carved at its own explicit CIDR.
resource "ipam_pool" "ukw" {
  id          = "ukw"
  parent_pool = ipam_pool.platform.id
  cidr        = "10.2.0.0/16"

  lifecycle {
    replace_triggered_by = [ipam_pool.platform.cidrs]
  }
}

# IPv6 root pool. A pool holds one address family, so IPv6 needs its own root.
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

# Grandchild pools carved as the next free /20 from the UK South pool.
resource "ipam_pool" "uks_env" {
  for_each = toset(["dev", "prod"])

  # prefix_length asks for the next free /20 inside uks, so the CIDR is chosen at apply time.
  # strategy sets how the provider picks that free block.
  id            = "uks-${each.key}"
  parent_pool   = ipam_pool.uks.id
  prefix_length = 20
  strategy      = "best-fit"
  labels = {
    environment = each.key
  }

  lifecycle {
    replace_triggered_by = [ipam_pool.uks.cidrs]
  }
}
