
# ─────────────────────────────────────────────────────────────────────────────
# Remote backend — state stored in S3, locking via DynamoDB
# (Provisioned by the bootstrap/ folder)
# ─────────────────────────────────────────────────────────────────────────────
terraform {
  backend "s3" {
    bucket         = "tfstate-cosmos-data-lake-82rrf8ku"
    key            = "infra/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "tflock-cosmos-data-lake-82rrf8ku"
    encrypt        = true
  }
}

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

resource "random_string" "suffix" {
  length  = 17
  upper   = false
  special = false
}

locals {
  bucket_name       = "data-pipeline-${random_string.suffix.result}"
  lambda_name       = "api-to-s3-${random_string.suffix.result}"
  test_zip_filename = "${path.module}/lambda_test_package.zip"
  test_source_file  = "${path.module}/lambda_function.py"
  test_s3_key       = "scripts/lambda_test_package.zip"
  output_prefix     = "output/"
}

resource "aws_s3_bucket" "data_pipeline" {
  bucket        = local.bucket_name
  force_destroy = true

  tags = {
    Name = local.bucket_name
  }
}

resource "aws_s3_bucket_versioning" "data_pipeline" {
  bucket = aws_s3_bucket.data_pipeline.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "data_pipeline" {
  bucket = aws_s3_bucket.data_pipeline.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "local_file" "lambda_code" {
  filename = local.test_source_file
  content  = <<EOF
def lambda_handler(event, context):
    return {
        "statusCode": 200,
        "body": "Hello World"
    }
EOF
}

data "archive_file" "lambda_zip" {
  type        = "zip"
  source_file = local_file.lambda_code.filename
  output_path = local.test_zip_filename
}

resource "aws_s3_object" "lambda_test_artifact" {
  bucket       = aws_s3_bucket.data_pipeline.id
  key          = local.test_s3_key
  source       = data.archive_file.lambda_zip.output_path
  content_type = "application/zip"
  etag         = data.archive_file.lambda_zip.output_md5
}

data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "lambda_exec" {
  name               = "api-to-s3-${random_string.suffix.result}-exec"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json

  tags = {
    Name = "api-to-s3-${random_string.suffix.result}-exec"
  }
}

data "aws_iam_policy_document" "lambda_s3_access" {
  statement {
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion"
    ]
    resources = [
      aws_s3_bucket.data_pipeline.arn,
      "${aws_s3_bucket.data_pipeline.arn}/*"
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:PutObject",
      "s3:PutObjectAcl"
    ]
    resources = [
      "${aws_s3_bucket.data_pipeline.arn}/${local.output_prefix}*"
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:ListBucket"
    ]
    resources = [
      aws_s3_bucket.data_pipeline.arn
    ]
  }
}

resource "aws_iam_policy" "lambda_s3_access" {
  name   = "api-to-s3-${random_string.suffix.result}-s3-access"
  policy = data.aws_iam_policy_document.lambda_s3_access.json
}

resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
  role       = aws_iam_role.lambda_exec.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy_attachment" "lambda_s3_access" {
  role       = aws_iam_role.lambda_exec.name
  policy_arn = aws_iam_policy.lambda_s3_access.arn
}

resource "aws_lambda_function" "api_to_s3" {
  function_name = local.lambda_name
  role          = aws_iam_role.lambda_exec.arn
  handler       = "lambda_function.lambda_handler"
  runtime       = "python3.12"
  timeout       = 30
  memory_size   = 128

  s3_bucket = aws_s3_bucket.data_pipeline.id
  s3_key    = aws_s3_object.lambda_test_artifact.key

  source_code_hash = data.archive_file.lambda_zip.output_base64sha256

  environment {
    variables = {
      BUCKET_NAME   = aws_s3_bucket.data_pipeline.id
      OUTPUT_PREFIX = local.output_prefix
      TEST_ARTIFACT = "s3://${aws_s3_bucket.data_pipeline.id}/${aws_s3_object.lambda_test_artifact.key}"
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.lambda_basic_execution,
    aws_iam_role_policy_attachment.lambda_s3_access,
    aws_s3_object.lambda_test_artifact
  ]

  tags = {
    Name = local.lambda_name
  }
}
