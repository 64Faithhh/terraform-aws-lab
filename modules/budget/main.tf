# A monthly cost budget that emails you before the lab costs real money.
# The first two AWS budgets in an account are free.

locals {
  # [type, percent]: email at 50% spent, 100% spent, and if AWS predicts 100%.
  alerts = [
    ["ACTUAL", 50],
    ["ACTUAL", 100],
    ["FORECASTED", 100],
  ]
}

resource "aws_budgets_budget" "this" {
  name         = "${var.name}-monthly"
  budget_type  = "COST"
  limit_amount = var.limit_usd
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = local.alerts

    content {
      notification_type          = notification.value[0]
      threshold                  = notification.value[1]
      threshold_type             = "PERCENTAGE"
      comparison_operator        = "GREATER_THAN"
      subscriber_email_addresses = [var.alert_email]
    }
  }
}
