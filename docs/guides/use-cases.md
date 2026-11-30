---
page_title: "Use cases: data source or ephemeral resources"
subcategory: ""
description: |-
  When to read environment variables with the environment_variables data source, and when to use the environment_variables and environment_sensitive_variables ephemeral resources.
---

# Use cases: data source or ephemeral resources

The provider reads the environment variables of the Terraform process in two ways:

- The [`environment_variables`](../data-sources/variables.md) data source.
- The [`environment_variables`](../ephemeral-resources/variables.md) and
  [`environment_sensitive_variables`](../ephemeral-resources/sensitive_variables.md)
  ephemeral resources. Use `environment_sensitive_variables` for secrets.

| | Data source | Ephemeral resources |
| --- | --- | --- |
| Terraform version | 1.0 or later | 1.10 or later |
| Stored in plan and state files | Yes | No |
| Reads the variables during | Plan. Applying a saved plan uses the values read during plan. | Plan, and again during apply. |
| Accepted in | Any expression | Ephemeral contexts only |

Terraform only accepts ephemeral values in the following contexts:

- provider blocks;
- write-only arguments of managed resources (Terraform 1.11 or later);
- provisioner and connection blocks;
- `locals`, other ephemeral resources, `check` blocks, and resource preconditions;
- `variable` blocks, and child module `output` blocks, declared with `ephemeral = true`.

## Which one to use

| Use case | Use | Why |
| --- | --- | --- |
| [Configure a provider](#configure-a-provider) | Ephemeral resources | Terraform doesn't store the credentials, and reads them again during apply. |
| [Set a secret with a write-only argument](#set-a-secret-with-a-write-only-argument) | `environment_sensitive_variables` | Terraform never stores the secret. |
| [Pass a secret to a provisioner](#pass-a-secret-to-a-provisioner) | `environment_sensitive_variables` | Terraform never stores the secret. |
| [Set a resource argument or an output](#set-a-resource-argument-or-an-output) | Data source | Terraform stores these values, so it rejects ephemeral values. |
| [Create a resource for each variable](#create-a-resource-for-each-variable) | Data source | `count` and `for_each` reject ephemeral values. |
| [Plan and apply in separate jobs](#plan-and-apply-in-separate-jobs) | Either | They read the variables at different times. |
| Use Terraform 1.9 or earlier | Data source | Ephemeral resources require Terraform 1.10 or later. |

## Configure a provider

Read credentials, such as tokens, with `environment_sensitive_variables`, and other
settings, such as regions, with `environment_variables`. Terraform never stores them,
and reads them again during apply.

Many providers already read their own environment variables, such as `GITHUB_TOKEN`.
The ephemeral resources are useful when the names differ, for example to configure
several provider aliases:

```terraform
ephemeral "environment_sensitive_variables" "github" {
  filter = "^GITHUB_TOKEN_ORG_(A|B)$"
}

provider "github" {
  alias = "org_a"
  owner = "org-a"
  token = ephemeral.environment_sensitive_variables.github.items["GITHUB_TOKEN_ORG_A"]
}

provider "github" {
  alias = "org_b"
  owner = "org-b"
  token = ephemeral.environment_sensitive_variables.github.items["GITHUB_TOKEN_ORG_B"]
}
```

## Set a secret with a write-only argument

Write-only arguments (Terraform 1.11 or later) accept ephemeral values, and Terraform
never stores them. Their names usually end with `_wo`:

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

## Pass a secret to a provisioner

Provisioner and connection blocks accept ephemeral values, for example an SSH
private key:

```terraform
ephemeral "environment_sensitive_variables" "ssh" {
  filter = "^SSH_PRIVATE_KEY$"
}

resource "terraform_data" "restart" {
  connection {
    type        = "ssh"
    host        = "app.example.com"
    user        = "deploy"
    private_key = ephemeral.environment_sensitive_variables.ssh.items["SSH_PRIVATE_KEY"]
  }

  provisioner "remote-exec" {
    inline = ["sudo systemctl restart app"]
  }
}
```

The `local-exec` provisioner doesn't need the provider: its command inherits the
environment variables of the Terraform process.

## Set a resource argument or an output

Terraform stores most resource arguments and root module outputs in plan and state
files, so it rejects ephemeral values there. It also rejects them in module input
variables that aren't declared with `ephemeral = true`. Use the data source instead:

```terraform
data "environment_variables" "ci" {
  filter = "^GITHUB_SHA$"
}

resource "aws_s3_bucket" "artifacts" {
  bucket = "example-artifacts"

  tags = {
    Commit = data.environment_variables.ci.items["GITHUB_SHA"]
  }
}

output "commit" {
  value = data.environment_variables.ci.items["GITHUB_SHA"]
}
```

Terraform plans an update of the resource whenever the variable changes.

To pass a secret to an argument that isn't write-only, wrap it with `sensitive()`, as
in `sensitive(data.environment_variables.api.items["API_KEY"])`. Terraform then hides
it in plan output, but still stores it in plan and state files. The `sensitive = true`
argument of the data source doesn't hide the values: it only Base64-encodes them.

## Create a resource for each variable

`count` and `for_each` reject ephemeral values. Use the data source, for example to
create a resource for each variable whose name matches a pattern:

```terraform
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

## Plan and apply in separate jobs

When a CI/CD pipeline saves a plan in one job and applies it in another:

- The data source reads the variables during plan, and stores their values in the
  saved plan. The apply job doesn't need the variables: Terraform applies the values
  read during plan. Protect the saved plan, which contains these values.
- The ephemeral resources read the variables during plan, and again during apply.
  The apply job must also set the variables, and Terraform uses their current
  values. This suits short-lived credentials, which can expire between plan and
  apply.
