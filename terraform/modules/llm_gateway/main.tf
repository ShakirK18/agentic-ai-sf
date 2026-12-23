################################################################################
# ECS service running LiteLLM
################################################################################
locals {
  port         = 4000
  idle_timeout = 180 # seconds a request may go without data

  # Bedrock inference profiles in the LiteLLM config, such as eu.anthropic.claude-sonnet-5-5
  profile_ids = [for model in yamldecode(file(var.config_file)).model_list : trimprefix(model.litellm_params.model, "bedrock/")]
}

resource "aws_ecs_cluster" "this" {
  name = var.name
}

resource "aws_ecs_task_definition" "litellm" {
  family                   = var.name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "ARM64"
  }

  container_definitions = jsonencode([{
    name         = "litellm"
    image        = var.image
    essential    = true
    portMappings = [{ containerPort = local.port }]
    stopTimeout  = 120 # lets answers in progress finish

    # Write the config to a file, then start LiteLLM the way its image normally does. The config
    # comes in as a variable, so changing it needs an apply but no new image.
    # Keep-alive must be longer than the load balancer's idle timeout, or requests fail now and then with 502.
    entryPoint = ["/bin/sh", "-c"]
    command = [join(" ", [
      "printf '%s' \"$LITELLM_CONFIG\" > /tmp/config.yaml &&",
      "exec /app/docker-entrypoint.sh --config /tmp/config.yaml --host 0.0.0.0 --port ${local.port} --num_workers 1",
      "--keepalive_timeout ${local.idle_timeout + 15}",
    ])]

    environment = [
      { name = "LITELLM_CONFIG", value = file(var.config_file) },
      { name = "GUARDRAIL_ID", value = aws_bedrock_guardrail.this.guardrail_id },
      { name = "GUARDRAIL_VERSION", value = aws_bedrock_guardrail_version.this.version },
      { name = "DATABASE_HOST", value = aws_db_instance.litellm.address },
      { name = "DATABASE_NAME", value = aws_db_instance.litellm.db_name },
      { name = "DATABASE_USERNAME", value = aws_db_instance.litellm.username },
      { name = "DATABASE_SSLMODE", value = "require" },
      { name = "LITELLM_LOCAL_MODEL_COST_MAP", value = "True" }, # use the prices in the image, so they only change with it
      { name = "LITELLM_TELEMETRY_DISABLED", value = "true" },
      { name = "NO_DOCS", value = "True" },
    ]
    secrets = [
      { name = "LITELLM_MASTER_KEY", valueFrom = aws_secretsmanager_secret.this["master-key"].arn },
      { name = "LITELLM_SALT_KEY", valueFrom = aws_secretsmanager_secret.this["salt-key"].arn },
      { name = "DATABASE_PASSWORD", valueFrom = aws_secretsmanager_secret.this["database-password"].arn },
    ]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.litellm.name
        awslogs-region        = data.aws_region.current.region
        awslogs-stream-prefix = "litellm"
      }
    }
  }])
}

resource "aws_ecs_service" "litellm" {
  name            = "litellm"
  cluster         = aws_ecs_cluster.this.id
  task_definition = aws_ecs_task_definition.litellm.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  enable_execute_command            = true # lets admins open a tunnel to the UI: see scripts/litellm_ui.sh
  health_check_grace_period_seconds = 300  # the first start also creates the database tables

  # Apply finishes only when LiteLLM is healthy. A version that never becomes healthy is rolled back.
  wait_for_steady_state = true
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = [aws_security_group.litellm.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.litellm.arn
    container_name   = "litellm"
    container_port   = local.port
  }

  depends_on = [
    aws_iam_role_policy.execution,
    aws_iam_role_policy.task,
    aws_lb_listener_rule.messages,
    aws_secretsmanager_secret_version.this,
    aws_vpc_security_group_egress_rule.litellm,
    aws_vpc_security_group_egress_rule.litellm_to_database,
    aws_vpc_security_group_ingress_rule.database_from_litellm,
  ]
}
