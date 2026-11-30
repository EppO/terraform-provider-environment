# Terraform Provider Environment [![release](https://github.com/EppO/terraform-provider-environment/actions/workflows/release.yml/badge.svg)](https://github.com/EppO/terraform-provider-environment/actions/workflows/release.yml)

Terraform provider that reads the environment variables of the Terraform process,
such as the variables of the CI/CD job running Terraform:

- The `environment_variables` data source reads them during plan. Terraform stores
  the result in plan and state files, so you can use it anywhere in your configuration.
- The `environment_variables` and `environment_sensitive_variables` ephemeral resources
  (Terraform 1.10 or later) read them in every plan and apply. Terraform never stores
  them in plan or state files, but only accepts them in some contexts, such as provider
  blocks and write-only arguments. Use `environment_sensitive_variables` for secrets.

## Which one to use

| Use case | Use |
| --- | --- |
| Configure a provider | Ephemeral resources |
| Set a secret with a write-only argument (Terraform 1.11 or later) | `environment_sensitive_variables` |
| Pass a secret to a provisioner or a connection | `environment_sensitive_variables` |
| Set a resource argument or an output | Data source |
| Create a resource for each variable, with `count` or `for_each` | Data source |
| Use Terraform 1.9 or earlier | Data source |

The [use cases guide](docs/guides/use-cases.md) explains these choices, with examples.

## Requirements

| Feature | Terraform version |
| --- | --- |
| Provider and `environment_variables` data source | 1.0 or later |
| `environment_variables` and `environment_sensitive_variables` ephemeral resources | 1.10 or later |
| Write-only arguments, to pass ephemeral values to managed resources | 1.11 or later |

Upgrading from v1? See the [v2.0.0 upgrade guide](docs/guides/version-2-upgrade.md)
for the breaking changes.

## Example

```hcl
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

# Reads the commit SHA, to store it in a resource tag.
data "environment_variables" "ci" {
  filter = "^GITHUB_SHA$"
}

resource "aws_s3_bucket" "artifacts" {
  bucket = "example-artifacts"

  tags = {
    Commit = data.environment_variables.ci.items["GITHUB_SHA"]
  }
}
```

More examples are available in the [examples](examples) directory and in the
[documentation](docs).

## Test

```shell
make test     # unit tests
make testacc  # unit and acceptance tests, requires Terraform
make cover    # unit and acceptance tests, with a coverage report
```

The acceptance tests of the ephemeral resources are skipped with Terraform versions
older than 1.10.

## Build

Run the following command to build the provider

```shell
make build
```

## Install

```shell
make install
```
