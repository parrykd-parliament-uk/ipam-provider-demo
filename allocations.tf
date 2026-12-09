# Reservations: exact CIDRs claimed in the platform pool.
# cidr claims this exact range, rather than asking for the next free block of a given size.
resource "ipam_allocation" "reserved" {
  for_each = {
    legacy = {
      cidr        = "10.0.0.0/16"
      description = "Legacy estate, not for allocation"
    }
    shared-services = {
      cidr        = "10.100.0.0/16"
      description = "Shared services, managed outside IPAM"
    }
    future = {
      cidr        = "10.255.0.0/16"
      description = "Held for future regions"
    }
  }

  pool        = ipam_pool.platform.id
  cidr        = each.value.cidr
  description = each.value.description
  labels = {
    kind = "reservation"
  }
}

# Requests for the next free CIDR from each child pool.
# prefix_length picks the next free block of that size, so the CIDR is known only after apply.
resource "ipam_allocation" "uks_dev_vnet" {
  pool          = ipam_pool.uks_env["dev"].id
  prefix_length = 24
  description   = "UK South dev application VNet"
  labels = {
    team = "app-dev"
  }
}

resource "ipam_allocation" "uks_prod_vnet" {
  pool          = ipam_pool.uks_env["prod"].id
  prefix_length = 24
  description   = "UK South prod application VNet"
  labels = {
    team = "app-prod"
  }
}

# Three /26s from uks-prod. count creates three separate allocations, each taking the next free /26.
resource "ipam_allocation" "uks_prod_subnet" {
  count         = 3
  pool          = ipam_pool.uks_env["prod"].id
  prefix_length = 26
  description   = "UK South prod subnet ${count.index}"
}

# A /64 subnet from the IPv6 child pool. /64 is the standard IPv6 subnet size.
resource "ipam_allocation" "uks_v6_subnet" {
  pool          = ipam_pool.uks_v6.id
  prefix_length = 64
  description   = "UK South IPv6 subnet"
}

# A /22 from the ukw child pool.
resource "ipam_allocation" "ukw_vnet" {
  pool          = ipam_pool.ukw.id
  prefix_length = 22
  description   = "UK West application VNet"
}
