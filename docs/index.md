---
layout: ""
page_title: "Provider: Environment"
description: |-
  The Environment provider reads the environment variables of the Terraform process with a data source, or with ephemeral resources, which Terraform never stores in plan or state files.
---

# Environment Provider

The Environment provider reads the environment variables of the Terraform process,
such as the variables of the CI/CD job running Terraform:

- The [`environment_variables`](./data-sources/variables.md) data source reads them
  during plan. Terraform stores the result in plan and state files, so you can use
  it anywhere in your configuration.
- The [`environment_variables`](./ephemeral-resources/variables.md) and
  [`environment_sensitive_variables`](./ephemeral-resources/sensitive_variables.md)
  ephemeral resources read them in every plan and apply. Terraform never stores
  them in plan or state files, but only accepts them in some contexts, such as
  provider blocks and write-only arguments.

Use the ephemeral resources for secrets and provider configuration, and the data
source for values that Terraform must store, such as resource arguments, outputs,
and `for_each`. The [use cases guide](./guides/use-cases.md) compares them, with
examples.

## Requirements

| Feature | Terraform version |
| --- | --- |
| Provider and `environment_variables` data source | 1.0 or later |
| `environment_variables` and `environment_sensitive_variables` ephemeral resources | 1.10 or later |
| Write-only arguments, to pass ephemeral values to managed resources | 1.11 or later |

Upgrading from v1? See the [v2.0.0 upgrade guide](./guides/version-2-upgrade.md)
for the breaking changes.

## Example Usage

Configure a provider with `environment_variables`:

```terraform
terraform {
  # Ephemeral resources require Terraform 1.10 or later.
  required_version = ">= 1.10"
}

# Reads the deployment settings exported by the CI/CD job running Terraform.
ephemeral "environment_variables" "deploy" {
  filter = "^DEPLOY_"
}

provider "aws" {
  # lookup returns a default value when the variable isn't set.
  region = lookup(ephemeral.environment_variables.deploy.items, "DEPLOY_REGION", "us-east-1")

  assume_role {
    role_arn = ephemeral.environment_variables.deploy.items["DEPLOY_ROLE_ARN"]
  }
}
```

Set a secret with `environment_sensitive_variables` and a write-only argument:

```terraform
terraform {
  # Write-only arguments require Terraform 1.11 or later.
  required_version = ">= 1.11"
}

# Reads the database password from the DB_PASSWORD environment variable.
ephemeral "environment_sensitive_variables" "database" {
  filter = "^DB_PASSWORD$"
}

resource "aws_db_instance" "example" {
  identifier          = "example"
  engine              = "postgres"
  instance_class      = "db.t4g.micro"
  allocated_storage   = 20
  username            = "app"
  skip_final_snapshot = true

  # Write-only arguments accept ephemeral values, and Terraform never stores them.
  password_wo = ephemeral.environment_sensitive_variables.database.items["DB_PASSWORD"]
  # Terraform can't detect changes to write-only arguments: increment the
  # version to update the password.
  password_wo_version = 1
}
```

Use the `environment_variables` data source for values that Terraform must store:

```terraform
# Reads the commit SHA exported by the CI/CD job running Terraform.
data "environment_variables" "ci" {
  filter = "^GITHUB_SHA$"
}

# Terraform stores resource arguments and outputs, so it rejects ephemeral values
# there: use the data source instead.
resource "aws_s3_bucket" "artifacts" {
  bucket = "example-artifacts"

  tags = {
    Commit = data.environment_variables.ci.items["GITHUB_SHA"]
  }
}

output "commit" {
  value = data.environment_variables.ci.items["GITHUB_SHA"]
}

# Creates a parameter for each FEATURE_* environment variable. count and for_each
# reject ephemeral values.
data "environment_variables" "features" {
  filter = "^FEATURE_"
}

resource "aws_ssm_parameter" "feature" {
  for_each = data.environment_variables.features.items

  name  = "/app/features/${lower(trimprefix(each.key, "FEATURE_"))}"
  type  = "String"
  value = each.value
}
```

## Schema

The provider has no configuration arguments.
