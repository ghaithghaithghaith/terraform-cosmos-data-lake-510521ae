output "s3_bucket_name" {
  value = aws_s3_bucket.data_pipeline.id
}

output "s3_bucket_arn" {
  value = aws_s3_bucket.data_pipeline.arn
}

output "s3_bucket_domain_name" {
  value = aws_s3_bucket.data_pipeline.bucket_domain_name
}

output "lambda_function_name" {
  value = aws_lambda_function.api_to_s3.function_name
}

output "lambda_function_arn" {
  value = aws_lambda_function.api_to_s3.arn
}

output "lambda_function_invoke_arn" {
  value = aws_lambda_function.api_to_s3.invoke_arn
}

output "lambda_function_last_modified" {
  value = aws_lambda_function.api_to_s3.last_modified
}

output "lambda_function_source_code_size" {
  value = aws_lambda_function.api_to_s3.source_code_size
}

output "lambda_function_version" {
  value = aws_lambda_function.api_to_s3.version
}

output "lambda_execution_role_name" {
  value = aws_iam_role.lambda_exec.name
}

output "lambda_execution_role_arn" {
  value = aws_iam_role.lambda_exec.arn
}

output "lambda_s3_policy_arn" {
  value = aws_iam_policy.lambda_s3_access.arn
}

output "test_artifact_s3_key" {
  value = aws_s3_object.lambda_test_artifact.key
}

output "test_artifact_s3_arn" {
  value = aws_s3_object.lambda_test_artifact.arn
}

output "test_artifact_version_id" {
  value = aws_s3_object.lambda_test_artifact.version_id
}
