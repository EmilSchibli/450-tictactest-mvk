output "environment" {
  value = var.environment
}

output "frontend_url" {
  value = "http://${aws_s3_bucket_website_configuration.frontend.website_endpoint}"
}

output "console_url" {
  value = "http://${aws_eip.web.public_ip}:7681"
}

output "version_url" {
  value = "http://${aws_eip.web.public_ip}:7682/version"
}

output "public_ip" {
  value = aws_eip.web.public_ip
}

output "instance_id" {
  value = aws_instance.web.id
}

output "artifact_bucket" {
  value = local.artifact_bucket
}

output "frontend_bucket" {
  value = local.frontend_bucket
}

output "aws_region" {
  value = var.aws_region
}
