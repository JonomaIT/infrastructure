# TEMPORARY, read only: finds the redirect ruleset that already exists in joshuel.com.br, so it can
# be imported. Prints only its id and shape, never the rules' text (this repo's logs are public).
data "cloudflare_rulesets" "probe" {
  zone_id = data.cloudflare_zone.main["joshuel.com.br"].id
}

locals {
  probe_ids = [for r in coalesce(data.cloudflare_rulesets.probe.rulesets, []) : r.id if r.phase == "http_request_dynamic_redirect" && r.kind == "zone"]
}

data "cloudflare_ruleset" "probe" {
  for_each = toset(local.probe_ids)

  zone_id = data.cloudflare_zone.main["joshuel.com.br"].id
  id      = each.value
}

output "probe" {
  description = "Shape of the existing redirect ruleset (temporary)"
  value = { for id, r in data.cloudflare_ruleset.probe : id => {
    updated = r.last_updated
    rules   = try(length(r.rules), 0)
    shape = [for x in try(coalesce(r.rules, []), []) : {
      action       = x.action
      enabled      = x.enabled
      mentions_www = strcontains(x.expression, "www.")
    }]
  } }
}
