terraform {
  required_version = "= 1.13.11"

  required_providers {
    grafana = {
      source  = "grafana/grafana"
      version = "= 5.2.0"
    }
  }

  backend "local" {}

  encryption {
    key_provider "pbkdf2" "perimeter" {
      passphrase = var.state_passphrase
    }

    method "aes_gcm" "perimeter" {
      keys = key_provider.pbkdf2.perimeter
    }

    state {
      method   = method.aes_gcm.perimeter
      enforced = true
    }

    plan {
      method   = method.aes_gcm.perimeter
      enforced = true
    }
  }
}

provider "grafana" {}
