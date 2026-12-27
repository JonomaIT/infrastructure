environment = "shared-services"
zones = [
  "joshuel.com.br",         # the platform's
  "draleticiapenin.com.br", # customer site (global/platform zone_owners)
]

# Confirmed by Joshuel (2026-12-09): the site's domain receives no email (contact is WhatsApp).
no_mail_zones = [
  "draleticiapenin.com.br",
]

# www of these zones did not resolve. draleticiapenin.com.br approved by Joshuel (2026-12-09).
www_redirect_zones = [
  "joshuel.com.br",
  "draleticiapenin.com.br",
]
