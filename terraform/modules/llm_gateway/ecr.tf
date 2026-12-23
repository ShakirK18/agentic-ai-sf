################################################################################
# Container image repository
# Tasks have no internet access, so the LiteLLM image is copied here first
################################################################################
resource "aws_ecr_repository" "litellm" {
  name                 = var.name
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true # images can be copied again, so destroy may delete them

  image_scanning_configuration {
    scan_on_push = true
  }
}
