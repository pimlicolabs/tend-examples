terraform {
  required_version = ">= 1.9" # a validation that reads another variable

  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "~> 2.115"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.9"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
    wireguard = {
      source  = "OJFord/wireguard"
      version = "0.5.0"
    }
  }
}
