# Fake AWS, so these tests are free and need no account.
mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
}

variables {
  name             = "test"
  github_repo      = "octo@123/lab@456"
  region           = "us-east-2"
  state_bucket_arn = "arn:aws:s3:::test-state"
  lab_prefix       = "test"
}

# apply (against the fake AWS) so the provider ARN in the trust policy is known.
run "only_pull_requests_from_this_repo_can_log_in" {
  command = apply

  assert {
    condition = (
      jsondecode(aws_iam_role.plan.assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"]
      == "repo:octo@123/lab@456:pull_request"
    )
    error_message = "Only pull requests in the given repo may assume the role."
  }

  assert {
    condition = (
      jsondecode(aws_iam_role.plan.assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:aud"]
      == "sts.amazonaws.com"
    )
    error_message = "The token audience must be sts.amazonaws.com."
  }
}

run "role_is_read_only" {
  command = apply

  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.plan_read_only.policy).Statement : alltrue([
        for a in flatten([s.Action]) : can(regex("^[a-z0-9]+:(Get|List|Describe|View)", a))
      ])
    ])
    error_message = "Every action must be Get, List, Describe or View (read-only)."
  }
}

run "bad_repo_rejected" {
  command = plan

  variables {
    github_repo = "not a repo"
  }

  expect_failures = [var.github_repo]
}
