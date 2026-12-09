moved {
  from = aws_security_group.web
  to   = module.tictactest.aws_security_group.web
}

moved {
  from = aws_eip.web
  to   = module.tictactest.aws_eip.web
}

moved {
  from = aws_eip_association.web
  to   = module.tictactest.aws_eip_association.web
}

moved {
  from = aws_instance.web
  to   = module.tictactest.aws_instance.web
}

moved {
  from = terraform_data.artifact_bucket
  to   = module.tictactest.terraform_data.artifact_bucket
}

moved {
  from = terraform_data.frontend_bucket
  to   = module.tictactest.terraform_data.frontend_bucket
}

moved {
  from = aws_s3_bucket_public_access_block.artifacts
  to   = module.tictactest.aws_s3_bucket_public_access_block.artifacts
}

moved {
  from = aws_s3_bucket_public_access_block.frontend
  to   = module.tictactest.aws_s3_bucket_public_access_block.frontend
}

moved {
  from = aws_s3_bucket_website_configuration.frontend
  to   = module.tictactest.aws_s3_bucket_website_configuration.frontend
}

moved {
  from = aws_s3_bucket_policy.frontend
  to   = module.tictactest.aws_s3_bucket_policy.frontend
}

moved {
  from = aws_s3_object.config
  to   = module.tictactest.aws_s3_object.config
}
