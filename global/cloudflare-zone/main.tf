# Zone-wide settings of the Cloudflare zones, owned by Terraform: the platform's zone and the
# customer zones of global/platform (zone_owners). Runs once, from shared-services (the zones are
# shared by every account). Records and load balancers live in dns-cloudflare and in the apps.
#
# Persistent: a destroy of everything leaves it (terraform-deploy persistent). Without these
# settings a zone falls back to Cloudflare's defaults, and a site behind it could stop working.
# The zones themselves are created in the Cloudflare dashboard (they hold the nameservers given to
# the registrar); this only reads them.

data "cloudflare_zone" "main" {
  for_each = toset(var.zones)

  filter = {
    name = each.value
  }
}

locals {
  settings = {
    ssl                      = "strict" # Cloudflare → origin over HTTPS, validating the ACM certificate
    always_use_https         = "on"     # visitor HTTP → 301 to HTTPS at the edge
    automatic_https_rewrites = "on"     # http:// links in HTML rewritten to https:// when possible
    min_tls_version          = "1.2"    # visitors: TLS 1.2 minimum
    tls_1_3                  = "on"
  }
}

resource "cloudflare_zone_setting" "main" {
  for_each = { for pair in setproduct(var.zones, keys(local.settings)) : "${pair[0]}/${pair[1]}" => { zone = pair[0], setting = pair[1] } }

  zone_id    = data.cloudflare_zone.main[each.value.zone].id
  setting_id = each.value.setting
  value      = local.settings[each.value.setting]
}

# Browser cache: respect what the origin sends (0). Cloudflare's default (4 hours) overrides
# "no-cache" on CSS, JS and text, so a visitor could keep an old file for hours after a deploy.
resource "cloudflare_zone_setting" "browser_cache_ttl" {
  for_each = toset(var.zones)

  zone_id    = data.cloudflare_zone.main[each.value].id
  setting_id = "browser_cache_ttl"
  value      = 0
}

# Zones that never send or receive email: say so in DNS, so nobody can spoof them (phishing
# "from" the domain) and mail servers drop such messages instead of delivering them.
#   null MX (RFC 7505)  → the domain receives no mail
#   SPF -all            → no server may send as the domain
#   DMARC p=reject      → receivers reject what fails the two above, subdomains too
locals {
  no_mail_records = merge([
    for z in var.no_mail_zones : {
      "${z}/mx"    = { zone = z, name = z, type = "MX", content = ".", priority = 0 }
      "${z}/spf"   = { zone = z, name = z, type = "TXT", content = "\"v=spf1 -all\"", priority = null }
      "${z}/dmarc" = { zone = z, name = "_dmarc.${z}", type = "TXT", content = "\"v=DMARC1; p=reject; sp=reject; adkim=s; aspf=s\"", priority = null }
    }
  ]...)
}

resource "cloudflare_dns_record" "no_mail" {
  for_each = local.no_mail_records

  zone_id  = data.cloudflare_zone.main[each.value.zone].id
  name     = each.value.name
  type     = each.value.type
  content  = each.value.content
  priority = each.value.priority
  proxied  = false
  ttl      = 3600
  comment  = "owner: platform, domain sends and receives no email (managed by Terraform)"
}
