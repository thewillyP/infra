resource "aws_budgets_budget" "month" {
  name         = "month"
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = local.dollars_a_month
  limit_unit   = "USD"

  dynamic "notification" {
    for_each = [50, 100]
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value
      threshold_type             = "PERCENTAGE"
      notification_type          = "ACTUAL"
      subscriber_email_addresses = [data.aws_ssm_parameter.email.value]
    }
  }
}
