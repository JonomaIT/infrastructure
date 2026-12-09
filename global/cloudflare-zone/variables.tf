# Only a guard: the validation stops this component from running in any other account.
# tflint-ignore: terraform_unused_declarations
variable "environment" {
  type        = string
  description = "Account holding this state: the zone is shared, so it runs only from shared-services"

  validation {
    condition     = var.environment == "shared-services"
    error_message = "cloudflare-zone runs only from shared-services."
  }
}

variable "zones" {
  type        = list(string)
  description = "Cloudflare zones whose settings Terraform owns: the platform's and the customer zones of global/platform (zone_owners)"

  validation {
    condition     = length(var.zones) >= 1
    error_message = "zones must list at least the platform's zone."
  }
}

variable "no_mail_zones" {
  type        = list(string)
  default     = []
  description = "Zones that never send or receive email: they get a null MX, SPF -all and DMARC reject. Remove a zone before it starts using email."

  validation {
    condition     = alltrue([for z in var.no_mail_zones : contains(var.zones, z)])
    error_message = "Every no_mail_zones entry must also be in zones."
  }
}

variable "www_redirect_zones" {
  type        = list(string)
  default     = []
  description = "Zones whose www.<zone> redirects (301) to https://<zone>. Leave a zone out if an app serves www itself."

  validation {
    condition     = alltrue([for z in var.www_redirect_zones : contains(var.zones, z)])
    error_message = "Every www_redirect_zones entry must also be in zones."
  }
}
