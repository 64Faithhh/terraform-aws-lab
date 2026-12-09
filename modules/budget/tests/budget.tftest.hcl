# Fake AWS, so these tests are free and need no account.
mock_provider "aws" {}

variables {
  name        = "test"
  alert_email = "me@example.com"
}

run "three_alerts_on_a_one_dollar_budget" {
  command = plan

  assert {
    condition     = length(aws_budgets_budget.this.notification) == 3
    error_message = "Budget must email at 50% actual, 100% actual and 100% forecast."
  }

  assert {
    condition     = aws_budgets_budget.this.limit_amount == "1" && aws_budgets_budget.this.time_unit == "MONTHLY"
    error_message = "Default budget must be $1 per month."
  }
}

run "bad_email_rejected" {
  command = plan

  variables {
    alert_email = "nope"
  }

  expect_failures = [var.alert_email]
}
