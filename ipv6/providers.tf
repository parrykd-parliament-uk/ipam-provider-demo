# Points the ipam provider at a local directory instead of a remote store.
provider "ipam" {
  # Pool and allocation documents are written as JSON under this directory:
  #   <path>/pools/<pool id>.json
  #   <path>/reservations/<pool id>.json
  # Relative paths resolve from the directory Terraform runs in.
  local = {
    path = "ipam-store"
  }
}
