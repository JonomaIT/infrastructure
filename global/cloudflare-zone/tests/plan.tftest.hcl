# Plans the component against each account tfvars with mocked providers (no credentials):
#   for f in $(find env -name "*.tfvars"); do terraform test -var-file="$f"; done

mock_provider "cloudflare" {
  mock_data "cloudflare_zone" {
    # 32 hex characters: cloudflare_ruleset validates the zone id's format.
    defaults = { id = "0123456789abcdef0123456789abcdef", account = { id = "account123" } }
  }
  mock_data "cloudflare_ip_ranges" {
    defaults = { ipv4_cidrs = ["173.245.48.0/20", "103.21.244.0/22"] }
  }
}

# main.tf imports this ruleset, and a mock provider cannot import: the test stands in for it.
override_resource {
  target = cloudflare_ruleset.redirects["joshuel.com.br"]
}

run "plan" {
  command = plan

  assert {
    condition = alltrue(flatten([
      for z in var.zones : [
        cloudflare_zone_setting.main["${z}/ssl"].value == "strict",
        cloudflare_zone_setting.main["${z}/always_use_https"].value == "on",
        cloudflare_zone_setting.browser_cache_ttl[z].value == 0,
      ]
    ]))
    error_message = "Every zone must use Full (strict), always redirect to HTTPS and respect the origin's cache headers."
  }

  assert {
    condition = alltrue(flatten([
      for z in var.no_mail_zones : [
        cloudflare_dns_record.no_mail["${z}/mx"].content == "." && cloudflare_dns_record.no_mail["${z}/mx"].priority == 0,
        cloudflare_dns_record.no_mail["${z}/spf"].content == "\"v=spf1 -all\"",
        startswith(cloudflare_dns_record.no_mail["${z}/dmarc"].content, "\"v=DMARC1; p=reject;"),
      ]
    ])) && length(cloudflare_dns_record.no_mail) == 3 * length(var.no_mail_zones)
    error_message = "A zone without email gets exactly a null MX, SPF -all and DMARC reject."
  }
}

run "www_redirects_to_the_apex" {
  command = plan

  assert {
    condition = alltrue(flatten([
      for z in var.www_redirect_zones : [
        cloudflare_dns_record.www[z].name == "www.${z}" && cloudflare_dns_record.www[z].proxied,
        cloudflare_ruleset.redirects[z].phase == "http_request_dynamic_redirect",
        cloudflare_ruleset.redirects[z].rules[0].expression == "(http.host eq \"www.${z}\")",
        cloudflare_ruleset.redirects[z].rules[0].action_parameters.from_value.status_code == 301,
        cloudflare_ruleset.redirects[z].rules[0].action_parameters.from_value.target_url.expression == "concat(\"https://${z}\", http.request.uri.path)",
      ]
    ]))
    error_message = "www.<zone> is a proxied record that the edge redirects (301) to https://<zone>, keeping the path."
  }
}

run "adopted_ruleset_keeps_its_name" {
  command = plan

  assert {
    condition     = cloudflare_ruleset.redirects["joshuel.com.br"].name == "default" && cloudflare_ruleset.redirects["draleticiapenin.com.br"].name == "redirects"
    error_message = "Renaming a ruleset destroys and recreates it."
  }
}

# The rollback of the redirect: take the zone off the list.
run "adopted_ruleset_stays_without_the_redirect" {
  command = plan

  variables {
    www_redirect_zones = ["draleticiapenin.com.br"]
  }

  assert {
    condition = (
      length(cloudflare_ruleset.redirects["joshuel.com.br"].rules) == 0 &&
      cloudflare_ruleset.redirects["joshuel.com.br"].name == "default" &&
      !contains(keys(cloudflare_dns_record.www), "joshuel.com.br") &&
      length(cloudflare_ruleset.redirects["draleticiapenin.com.br"].rules) == 1
    )
    error_message = "Off the list, the zone loses the www record and the rule, never the ruleset it already had."
  }
}

run "www_zone_outside_zones_is_refused" {
  command = plan

  variables {
    www_redirect_zones = ["other.com.br"]
  }

  expect_failures = [var.www_redirect_zones]
}

run "no_mail_zone_outside_zones_is_refused" {
  command = plan

  variables {
    no_mail_zones = ["other.com.br"]
  }

  expect_failures = [var.no_mail_zones]
}
