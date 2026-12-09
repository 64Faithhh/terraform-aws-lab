# Tests run against a FAKE AWS (mock_provider), so they're free and need no account.
mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b"]
    }
  }
}

variables {
  name = "test"
}

run "public_subnet_gets_public_ips" {
  command = plan

  assert {
    condition     = aws_subnet.public.map_public_ip_on_launch == true
    error_message = "Public subnet must give instances a public IP."
  }

  assert {
    condition     = aws_subnet.private.map_public_ip_on_launch == false
    error_message = "Private subnet must NOT give instances a public IP."
  }
}

run "private_route_table_has_no_internet_route" {
  command = plan

  assert {
    condition     = length(aws_route_table.private.route) == 0
    error_message = "Private subnet must have no route to the internet (no NAT, no IGW)."
  }
}

run "bad_cidr_rejected" {
  command = plan

  variables {
    vpc_cidr = "nope"
  }

  expect_failures = [var.vpc_cidr]
}
