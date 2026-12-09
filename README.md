# IPAM provider demo: local backend and local store

This demo uses the [appvia/ipam](https://registry.terraform.io/providers/appvia/ipam/latest/docs) Terraform provider (v0.2.1) with:

- a **local Terraform backend**: state is written to `terraform.tfstate` in each root folder;
- a **local IPAM store**: pool and reservation documents are JSON files under `ipam-store/` in each root folder.

The demo is split into two independent Terraform roots, because a pool holds one address family:

- [ipv4/](/C:/Git/ipam-provider-demo/ipv4) models the `10.0.0.0/8` private range;
- [ipv6/](/C:/Git/ipam-provider-demo/ipv6) models the `fd00::/48` private IPv6 range (ULA).

Each root has its own state and store, so either one can be applied on its own.

IPv4 and IPv6 can also live in one state, but only by combining both families into a single root module (one folder with the pools, reservations and requests from both `ipv4/` and `ipv6/`, and one `terraform.tfstate`). Do not point two separate roots at the same `terraform.tfstate`: each plan would see the other root's resources as unmanaged and propose destroying them.

The IPv4 root demonstrates:

1. reserves ranges that must never be handed out (`legacy`, `shared-services`, `future`);
2. carves child pools (`uks`, `ukw`) at explicit CIDRs, and `uks-dev` and `uks-prod` as the next free `/20` from `uks`;
3. requests allocations from those pools with `prefix_length`, and reads them back with data sources.

The IPv6 root (`ipv6/`) carves `uks-v6` as the next free `/52` from `platform-v6`, then requests a `/64` subnet from it.

## What gets deployed

Each `terraform apply` is independent, with no cloud resources involved.

`ipv4/` creates 14 managed resources and 2 data sources:

| Kind | Count | Items |
| --- | --- | --- |
| `ipam_pool` | 5 | `platform` (`10.0.0.0/8`, root), `uks` (`10.1.0.0/16`), `ukw` (`10.2.0.0/16`), `uks-dev` and `uks-prod` (next free `/20` from `uks`) |
| `ipam_allocation` (reservations) | 3 | `legacy` `10.0.0.0/16`, `shared-services` `10.100.0.0/16`, `future` `10.255.0.0/16`, all held in `platform` |
| `ipam_allocation` (requests) | 5 | `uks_dev_vnet` and `uks_prod_vnet` (`/24`), three `uks_prod_subnet` (`/26`), `ukw_vnet` (`/22`) |
| `data.ipam_pool` | 1 | Reads `platform` and its allocations back |
| `data.ipam_allocation` | 1 | Reads `uks_dev_vnet` back by pool and ID |

`ipv6/` creates 3 managed resources: `platform-v6` (`fd00::/48`, root), `uks-v6` (next free `/52` from `platform-v6`) and `uks_v6_subnet` (`/64`).

Terraform state goes to `terraform.tfstate` in each root, and the provider writes the pool and reservation JSON documents to that root's `ipam-store/`.

## How the code works

### Terraform and provider setup

`terraform.tf` (in each root) sets the minimum Terraform version and pins the `appvia/ipam` provider to `~> 0.2.1`, which accepts 0.2.x patch releases only. The `backend "local"` block stores Terraform state in `terraform.tfstate` rather than a remote bucket.

`providers.tf` configures the `ipam` provider with `local = { path = "ipam-store" }`. This tells the provider to write pool and reservation documents to a directory on disk instead of calling a remote IPAM service. Configuring the provider makes no store calls by itself.

The demo has no input variables. The store path, the root ranges and the reserved ranges are literal values in the resources that use them, so every value is visible where it is applied.

### Pools (`ipv4/pools.tf`, `ipv6/pools.tf`)

A pool is a named range that the provider tracks. Pools form a tree, and each child is carved from its `parent_pool`.

- **`ipam_pool.platform`** is the root. It has no parent, and it owns `10.0.0.0/8` through `cidrs`.
- **`ipam_pool.uks` and `ipam_pool.ukw`** are children with an explicit `cidr`. The provider takes exactly that range from the parent, so `10.1.0.0/16` and `10.2.0.0/16` are fixed in the configuration.
- **`ipam_pool.uks_env`** creates `uks-dev` and `uks-prod` with `for_each` over a set of two environments. Each one sets `prefix_length = 20`, which means "the next free `/20` in `uks`". The provider picks the block at apply time, so the CIDR isn't written in the configuration.
- **`ipam_pool.platform_v6`** (in `ipv6/`) is the IPv6 root, with `cidrs = ["fd00::/48"]`. It's a separate root because a pool holds one address family, and `family` is set by the provider from its CIDRs.
- **`ipam_pool.uks_v6`** (in `ipv6/`) is an IPv6 child with `prefix_length = 52`, so the provider picks the next free `/52` from `platform-v6`. It uses the same `replace_triggered_by` as the IPv4 children.
- **`strategy = "best-fit"`** controls how the provider picks that free block. `best-fit` takes the smallest free block that fits, and breaks ties by lowest address, so large blocks stay whole for large requests. The other option is `lowest`, which takes the lowest free address. `best-fit` is the default for new pools, and the code sets it explicitly for clarity.
- **`labels`** is metadata stored with the pool. It doesn't change how allocation works.
- **`lifecycle { replace_triggered_by = [...] }`** handles parent changes. The provider replaces a pool when its `cidrs`, `parent_pool`, `prefix_length` or `cidr` change, and it refuses to delete a pool that still has children. Adding `replace_triggered_by` on each child means a parent replacement also replaces its children, and Terraform destroys them in the right order.

### Reservations (`ipv4/allocations.tf`)

- **`ipam_allocation.reserved`** uses `for_each` over a map of three ranges defined in the resource, creating one entry per map key. Each one sets `cidr`, which claims that exact range in the platform pool. The range is never handed to a request. This is how the demo shows reserved space.

### Allocation requests (`ipv4/allocations.tf`, `ipv6/allocations.tf`)

Requests use `prefix_length` rather than `cidr`. The provider returns the next free block of that size from the named pool, so the result isn't known until apply. The exact blocks depend on the order the provider creates requests in, so check them with `terraform output`.

- **`uks_dev_vnet`** asks `uks-dev` for a `/24`.
- **`uks_prod_vnet`** asks `uks-prod` for a `/24`.
- **`uks_prod_subnet`** uses `count = 3` to make three separate `/26` requests from `uks-prod`. Each one gets the next free block. `count.index` only numbers the descriptions.
- **`ukw_vnet`** asks `ukw` for a `/22`.
- **`uks_v6_subnet`** (in `ipv6/`) asks `uks-v6` for a `/64`, the standard IPv6 subnet size. The provider returns the first free `/64` in that pool.

### Data sources (`ipv4/data.tf`)

- **`data.ipam_pool.platform`** reads the platform pool back. It's the only read that exposes the `allocations` map, which the resource doesn't expose.
- **`data.ipam_allocation.uks_dev_vnet`** reads one allocation by pool and ID. It repeats what the resource already returns, and shows the lookup a separate Terraform state would use.

Both data sources read after the resources they depend on, so their values appear on the second apply, not the first.

### Outputs (`ipv4/outputs.tf`, `ipv6/outputs.tf`)

- **`pool_cidrs`** combines the CIDRs of every pool into one map. The IPv4 root uses `merge` for the fixed pools, and a `for` expression for the `uks_env` pools.
- **`reserved_cidrs`** (IPv4 only) returns each reserved range.
- **`allocated_cidrs`** returns the CIDRs handed out by the requests. `uks_prod_subnet` is a list because `count` creates three resources.
- **`platform_allocations`** (IPv4 only) returns the allocations map from the platform data source. It lists reservations and child-pool carve-outs.
- **`uks_dev_vnet_from_data_source`** (IPv4 only) returns the `cidr` and `prefix_length` from the allocation data source, so they can be compared with `allocated_cidrs`.

## Layout

| Path | Purpose |
| --- | --- |
| `ipv4/terraform.tf`, `ipv6/terraform.tf` | Terraform version, provider pin, local backend |
| `ipv4/providers.tf`, `ipv6/providers.tf` | `ipam` provider pointed at each root's local store |
| `ipv4/pools.tf`, `ipv6/pools.tf` | Root, child and grandchild pools |
| `ipv4/allocations.tf`, `ipv6/allocations.tf` | Reservations and allocation requests |
| `ipv4/data.tf` | Data sources reading the platform pool and one VNet |
| `ipv4/outputs.tf`, `ipv6/outputs.tf` | Pool CIDRs, reservations, allocations and read-back values |

## Prerequisites

- Terraform 1.6 or later (tested with 1.15.8)
- Network access to `registry.terraform.io` for the first `terraform init`

## Run it

```powershell
cd C:\Git\ipam-provider-demo\ipv4
terraform init
terraform apply
terraform apply   # second apply, so the data sources read the created resources

cd ..\ipv6
terraform init
terraform apply
```

Then inspect the store and outputs:

```powershell
Get-ChildItem -Recurse ipv4\ipam-store
Get-Content ipv4\ipam-store\pools\uks-dev.json
terraform -chdir=ipv4 output allocated_cidrs
terraform -chdir=ipv4 output platform_allocations
terraform -chdir=ipv6 output allocated_cidrs
```

Expected allocations for the IPv4 root:

| Request | Pool | CIDR |
| --- | --- | --- |
| `uks_dev_vnet` (`/24`) | `uks-dev` | `10.1.16.0/24` |
| `uks_prod_vnet` (`/24`) | `uks-prod` | `10.1.1.0/24` |
| `uks_prod_subnet[0..2]` (`/26`) | `uks-prod` | `10.1.0.0/26`, `10.1.0.64/26`, `10.1.0.128/26` |
| `ukw_vnet` (`/22`) | `ukw` | `10.2.0.0/22` |

Expected allocation for the IPv6 root:

| Request | Pool | CIDR |
| --- | --- | --- |
| `uks_v6_subnet` (`/64`) | `uks-v6` | `fd00::/64` |

`platform_allocations` lists the reservations and child-pool carve-outs (`pool:<child>:<incarnation>`) held in the platform pool.

Run `terraform plan -detailed-exitcode` in each root; it returns `0` once that root has converged.

## Reset

Run this in each root folder:

```powershell
terraform destroy
Remove-Item -Recurse -Force ipam-store, terraform.tfstate, terraform.tfstate.backup -ErrorAction SilentlyContinue
```

`terraform destroy` fails with `pool_not_empty` if a pool still holds allocations, so destroy the allocations first. Terraform orders this automatically because the allocations depend on the pools.

## Notes

- The `local` store is for development and single-host use only. Don't point it at a network share.
- Configuring the provider makes no store calls; the first read or write creates `ipam-store/` in that root.
- Each `ipam_pool` and `ipam_allocation` ID is stored in Terraform state. Don't edit the JSON documents by hand; use Terraform or the `ipam` CLI.
- Each root's `ipam-store/` and `terraform.tfstate` are committed so the demo can be shown without an apply. Run `terraform plan` in each root to confirm they still match the configuration.
