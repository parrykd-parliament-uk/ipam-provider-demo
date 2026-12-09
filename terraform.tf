# Minimum Terraform version, tested with 1.15.8.
terraform {
  required_version = ">= 1.6"

  # The ~> constraint accepts 0.2.1 and later patch releases in the 0.2.x line only.
  required_providers {
    ipam = {
      source  = "appvia/ipam"
      version = "~> 0.2.1"
    }
  }

  # State is kept in terraform.tfstate here, separate from the IPAM documents in ipam-store/.
  backend "local" {
    path = "terraform.tfstate"
  }
}
