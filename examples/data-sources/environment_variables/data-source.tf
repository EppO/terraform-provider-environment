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
