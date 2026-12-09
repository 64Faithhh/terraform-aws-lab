# Fake AWS, so these tests are free and need no account.
mock_provider "aws" {
  mock_data "aws_ssm_parameter" {
    defaults = {
      value = "ami-0123456789abcdef0"
    }
  }
}

variables {
  name              = "test"
  vpc_id            = "vpc-12345678"
  subnet_id         = "subnet-12345678"
  allowed_http_cidr = "203.0.113.10/32"
}

run "off_by_default" {
  command = plan

  assert {
    condition     = length(aws_instance.this) == 0
    error_message = "The server must be OFF unless enabled = true (it is the only part that costs money)."
  }
}

run "on_when_enabled" {
  command = plan

  variables {
    enabled = true
  }

  assert {
    condition     = length(aws_instance.this) == 1
    error_message = "enabled = true must create exactly one server."
  }

  assert {
    condition     = aws_instance.this[0].metadata_options[0].http_tokens == "required"
    error_message = "IMDSv2 must be required."
  }
}

run "http_only_from_allowed_cidr" {
  command = plan

  assert {
    condition     = aws_vpc_security_group_ingress_rule.http.from_port == 80 && aws_vpc_security_group_ingress_rule.http.to_port == 80
    error_message = "The only way in must be HTTP port 80 (no SSH/22)."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.http.cidr_ipv4 == "203.0.113.10/32"
    error_message = "HTTP must be open only to allowed_http_cidr."
  }
}

run "bad_cidr_rejected" {
  command = plan

  variables {
    allowed_http_cidr = "my ip"
  }

  expect_failures = [var.allowed_http_cidr]
}
