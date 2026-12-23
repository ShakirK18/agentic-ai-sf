################################################################################
# Container image repository
################################################################################
resource "aws_ecr_repository" "agent" {
  name                 = replace(var.runtime_name, "_", "-")
  image_tag_mutability = "IMMUTABLE" # a tag always means the same code, so rollback can be trusted
  force_delete         = true        # images can be rebuilt, so destroy may delete them

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "agent" {
  repository = aws_ecr_repository.agent.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Delete untagged images after 14 days. Tagged ones stay, because prod or a rollback may need them"
      selection    = { tagStatus = "untagged", countType = "sinceImagePushed", countUnit = "days", countNumber = 14 }
      action       = { type = "expire" }
    }]
  })
}
