data "cloudflare_zone" "domain" {
  filter = {
    name = local.domain
  }
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "server" {
  account_id = data.cloudflare_zone.domain.account.id
  name       = "clearml-server"
  config_src = "cloudflare"
}

data "cloudflare_zero_trust_tunnel_cloudflared_token" "server" {
  account_id = data.cloudflare_zone.domain.account.id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.server.id
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "server" {
  account_id = data.cloudflare_zone.domain.account.id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.server.id

  config = {
    ingress = [
      {
        hostname = local.web_name
        service  = "http://webserver:80"
      },
      {
        hostname = local.api_name
        service  = "http://apiserver:8008"
      },
      {
        hostname = local.files_name
        service  = "http://fileserver:8081"
      },
      {
        service = "http_status:404"
      },
    ]
  }
}

resource "cloudflare_zero_trust_access_policy" "me" {
  account_id       = data.cloudflare_zone.domain.account.id
  name             = "me"
  decision         = "allow"
  session_duration = "720h"

  include = [{
    email = {
      email = data.aws_ssm_parameter.email.value
    }
  }]
}

resource "cloudflare_zero_trust_access_application" "web" {
  account_id       = data.cloudflare_zone.domain.account.id
  name             = "ClearML"
  type             = "self_hosted"
  domain           = local.web_name
  session_duration = "720h"

  policies = [{
    id         = cloudflare_zero_trust_access_policy.me.id
    precedence = 1
  }]
}

resource "cloudflare_dns_record" "server" {
  for_each   = toset([local.web_name, local.api_name, local.files_name])
  depends_on = [cloudflare_zero_trust_access_application.web]

  zone_id = data.cloudflare_zone.domain.zone_id
  name    = each.value
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.server.id}.cfargotunnel.com"
  ttl     = 1
  proxied = true
}
