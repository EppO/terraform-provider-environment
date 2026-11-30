---
page_title: "Upgrade to v2.0.0"
subcategory: ""
description: |-
  The breaking changes of v2.0.0 of the Environment provider, and how to update configurations written for v1.
---

# Upgrade to v2.0.0

v2.0.0 adds the `environment_variables` and `environment_sensitive_variables`
ephemeral resources, which read environment variables without storing them in plan
or state files. The `environment_variables` data source remains supported: the
[use cases guide](./use-cases.md) explains which one to use.

v2.0.0 also has the following breaking changes. To keep using v1 for now, pin the
provider version:

```terraform
terraform {
  required_providers {
    environment = {
      source  = "EppO/environment"
      version = "~> 1.3"
    }
  }
}
```

## Terraform 1.0 or later

v2.0.0 requires Terraform 1.0 or later, because the provider now uses version 6 of
the Terraform plugin protocol. The ephemeral resources require Terraform 1.10 or
later.

Terraform 0.12 to 0.15 already couldn't install v1.3.5 or later from the Terraform
Registry, because these releases declare plugin protocol version 6.

## The data source `id` attribute is read-only

The `id` attribute of the `environment_variables` data source is a random UUID that
changes on every read. v1 also accepted an `id` argument, and then overwrote its
value. v2.0.0 rejects it:

```text
Error: Invalid Configuration for Read-Only Attribute
```

Remove the `id` argument from your `environment_variables` data blocks. References
to the attribute, such as `data.environment_variables.example.id`, still work.
