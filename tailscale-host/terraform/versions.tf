terraform {
  required_version = ">= 1.9"

  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "~> 2.115"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.9"
    }
  }
}
