variable "state_passphrase" {
  type        = string
  sensitive   = true
  description = "Encryption passphrase injected into the approved apply environment."
}

variable "datasource_uid" {
  type        = string
  description = "UID of the approved existing Prometheus datasource."

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]+$", var.datasource_uid))
    error_message = "Use an existing Prometheus datasource UID."
  }
}

variable "contact_point" {
  type        = string
  description = "Name of the approved existing Grafana contact point."

  validation {
    condition     = trimspace(var.contact_point) != ""
    error_message = "Specify an approved contact point name."
  }
}

variable "scrape_instance" {
  type        = string
  description = "Prometheus instance label for the approved t640 scrape target."
  default     = "default"
}

variable "scrape_job" {
  type        = string
  description = "Prometheus job label for the approved t640 scrape target."
  default     = "integrations/node_exporter"
}

variable "enable_paging" {
  type        = bool
  description = "Unpause rules only after the monitored pilot and explicit routing approval."
  default     = false
}
