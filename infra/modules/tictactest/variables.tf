variable "environment" {
  description = "Name der Umgebung (staging oder prod)."
  type        = string
}

variable "aws_region" {
  description = "Region des Learner Labs."
  type        = string
}

variable "instance_type" {
  description = "Kleine Instanz. t3.micro hat 1 GB RAM."
  type        = string
  default     = "t3.micro"
}

variable "key_name" {
  description = "Name des SSH-Schluessels im AWS-Konto."
  type        = string
}

variable "ssh_cidr" {
  description = "Einzige Adresse, die SSH darf, als CIDR, zum Beispiel 203.0.113.10/32."
  type        = string

  validation {
    condition     = can(cidrnetmask(var.ssh_cidr))
    error_message = "ssh_cidr muss ein CIDR sein, zum Beispiel 203.0.113.10/32."
  }
}

variable "instance_profile_name" {
  description = "Vorhandenes Lab-Profil. Es wird keine eigene IAM-Rolle angelegt."
  type        = string
  default     = "LabInstanceProfile"
}

variable "bucket_env_suffix" {
  description = "Optionales Suffix fuer S3-Buckets (leer fuer uebernommenes staging, -prod fuer prod)."
  type        = string
  default     = ""
}

variable "security_group_name_prefix" {
  description = "Optionaler name_prefix fuer die Security Group."
  type        = string
  default     = null
}
