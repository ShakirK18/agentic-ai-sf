environment = "test"
region      = "eu-west-1"

# image_tag and prod_version aren't here, because the Deploy workflow chooses them.
# alarm_email isn't either, because this file is public. Set it as a secret in GitHub.

# Scores real conversations with AWS's evaluators. Turning it on stores what users ask and
# get told in CloudWatch, so read "Evaluations" in terraform/README.md first.
live_evaluations = false
