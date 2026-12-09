variable "aws_region" {
  type    = string
  default = "us-west-2"
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "key_name" {
  type = string
}

variable "ssh_cidr" {
  type = string
}

variable "instance_profile_name" {
  type    = string
  default = "LabInstanceProfile"
}
