resource "random_password" "secret" {
  for_each = toset([
    "web password", "session", "token",
    "apiserver key", "apiserver secret", "fileserver key", "fileserver secret", "jobs key", "jobs secret",
  ])

  length  = 50
  special = false
  numeric = false
}

locals {
  secret = { for name, password in random_password.secret : name => password.result }

  server = {
    TUNNEL_TOKEN  = data.cloudflare_zero_trust_tunnel_cloudflared_token.server.token
    API_URL       = "https://${local.api_name}"
    FILES_URL     = "https://${local.files_name}"
    COOKIE_DOMAIN = ".${local.domain}"
    FILES_KEY     = aws_iam_access_key.jobs.id
    FILES_SECRET  = aws_iam_access_key.jobs.secret

    CLEARML__secure__http__session_secret__apiserver      = local.secret["session"]
    CLEARML__secure__auth__token_secret                   = local.secret["token"]
    CLEARML__secure__credentials__apiserver__user_key     = local.secret["apiserver key"]
    CLEARML__secure__credentials__apiserver__user_secret  = local.secret["apiserver secret"]
    CLEARML__secure__credentials__fileserver__user_key    = local.secret["fileserver key"]
    CLEARML__secure__credentials__fileserver__user_secret = local.secret["fileserver secret"]
    CLEARML__secure__credentials__jobs__user_key          = local.secret["jobs key"]
    CLEARML__secure__credentials__jobs__user_secret       = local.secret["jobs secret"]

    CLEARML__apiserver__auth__fixed_users__users = jsonencode([{
      username = "admin"
      password = base64encode(random_password.secret["web password"].bcrypt_hash)
      name     = "admin"
    }])
  }

  jobs = {
    CLEARML_API_HOST       = "https://${local.api_name}"
    CLEARML_WEB_HOST       = "https://${local.web_name}"
    CLEARML_FILES_HOST     = "https://${local.files_name}"
    CLEARML_API_ACCESS_KEY = local.secret["jobs key"]
    CLEARML_API_SECRET_KEY = local.secret["jobs secret"]
    AWS_ACCESS_KEY_ID      = aws_iam_access_key.jobs.id
    AWS_SECRET_ACCESS_KEY  = aws_iam_access_key.jobs.secret
    AWS_DEFAULT_REGION     = data.aws_region.here.region
  }
}

resource "aws_ssm_parameter" "server" {
  for_each = nonsensitive(toset(keys(local.server)))

  name  = "/clearml/server/${each.value}"
  type  = "SecureString"
  value = local.server[each.value]
}

resource "aws_ssm_parameter" "jobs" {
  for_each = nonsensitive(toset(keys(local.jobs)))

  name  = "/clearml/jobs/${each.value}"
  type  = "SecureString"
  value = local.jobs[each.value]
}

resource "aws_ssm_parameter" "web_password" {
  name  = "/clearml/web-password"
  type  = "SecureString"
  value = local.secret["web password"]
}
