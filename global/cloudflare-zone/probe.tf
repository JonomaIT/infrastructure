# TEMPORARY, read only: shape of the redirect rulesets that exist in the zones, to import the one of
# joshuel.com.br. Never prints the rules' text (this repo's logs are public). The other zone has one
# known rule: it proves that the reading sees rules.
data "cloudflare_ruleset" "probe" {
  for_each = {
    "joshuel.com.br"         = "b58a5b6d6d5141c5af4b523076b47143"
    "draleticiapenin.com.br" = "6002cd6d553a4864ac7b6485410aec32"
  }

  zone_id       = data.cloudflare_zone.main[each.key].id
  id            = each.value
  include_rules = true
}

output "probe" {
  description = "Shape of the existing redirect rulesets (temporary)"
  value = { for z, r in data.cloudflare_ruleset.probe : z => {
    phase      = r.phase
    kind       = r.kind
    version    = r.version
    rules_null = r.rules == null
    rules      = try(length(r.rules), -1)
  } }
}
